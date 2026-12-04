// Twitch token cache + IGDB upstream client, ported from
// ../../../../server/igdb.ts. Credentials are read only via the injected
// `env` (Deno.env.get in production) and are never logged or returned.

import type { IgdbQuery } from "./queries.ts";

const TWITCH_TOKEN_URL = "https://id.twitch.tv/oauth2/token";
const IGDB_API_URL = "https://api.igdb.com/v4";
export const REQUEST_TIMEOUT_MS = 12_000;
export const MAX_ATTEMPTS = 2;
export const TOKEN_REFRESH_MARGIN_SECONDS = 300;
const RETRYABLE_STATUSES = new Set([408, 429, 500, 502, 503, 504]);

export type FetchLike = (input: string, init?: RequestInit) => Promise<Response>;

export type UpstreamFailure = "timeout" | "rate_limited" | "error" | "not_configured";

export class UpstreamError extends Error {
  constructor(readonly kind: UpstreamFailure, readonly status?: number) {
    super(`IGDB upstream ${kind}`);
    this.name = "UpstreamError";
  }
}

export type IgdbClientOptions = {
  fetch?: FetchLike;
  env?: (name: string) => string | undefined;
  now?: () => number;
  sleep?: (ms: number) => Promise<void>;
  timeoutMs?: number;
};

export type IgdbClient = {
  request<T>(query: IgdbQuery): Promise<T[]>;
};

/** Delay before the next attempt: Retry-After (max 2 s) or 300 ms·2ⁿ. */
export function retryDelayMs(retryAfterHeader: string | null, attempt: number): number {
  const retryAfter = Number(retryAfterHeader);
  if (retryAfterHeader !== null && Number.isFinite(retryAfter) && retryAfter > 0) {
    return Math.min(retryAfter * 1_000, 2_000);
  }
  return 300 * 2 ** attempt;
}

export function createIgdbClient(options: IgdbClientOptions = {}): IgdbClient {
  const doFetch: FetchLike = options.fetch ?? ((input, init) => fetch(input, init));
  const env = options.env ?? ((name: string) => Deno.env.get(name));
  const now = options.now ?? (() => Date.now());
  const sleep = options.sleep ??
    ((ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms)));
  const timeoutMs = options.timeoutMs ?? REQUEST_TIMEOUT_MS;

  // Module-scope cache in production (one client per isolate).
  let cachedToken: { value: string; expiresAt: number } | null = null;
  let pendingToken: Promise<string> | null = null;

  function credentials() {
    const clientId = env("TWITCH_CLIENT_ID");
    const clientSecret = env("TWITCH_CLIENT_SECRET");
    if (!clientId || !clientSecret) throw new UpstreamError("not_configured");
    return { clientId, clientSecret };
  }

  async function fetchWithRetry(url: string, init: RequestInit): Promise<Response> {
    for (let attempt = 0; attempt < MAX_ATTEMPTS; attempt += 1) {
      const isLastAttempt = attempt === MAX_ATTEMPTS - 1;
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), timeoutMs);
      try {
        const response = await doFetch(url, { ...init, signal: controller.signal });
        if (!isLastAttempt && RETRYABLE_STATUSES.has(response.status)) {
          await response.body?.cancel();
          await sleep(retryDelayMs(response.headers.get("retry-after"), attempt));
          continue;
        }
        return response;
      } catch {
        if (!isLastAttempt) {
          await sleep(retryDelayMs(null, attempt));
          continue;
        }
        throw new UpstreamError(controller.signal.aborted ? "timeout" : "error");
      } finally {
        clearTimeout(timer);
      }
    }
    throw new UpstreamError("error");
  }

  function failureFor(status: number): UpstreamError {
    if (status === 429) return new UpstreamError("rate_limited", status);
    if (status === 408 || status === 504) return new UpstreamError("timeout", status);
    return new UpstreamError("error", status);
  }

  async function requestToken(): Promise<string> {
    const { clientId, clientSecret } = credentials();
    const startedAt = now();
    const response = await fetchWithRetry(TWITCH_TOKEN_URL, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        client_id: clientId,
        client_secret: clientSecret,
        grant_type: "client_credentials",
      }),
    });
    if (!response.ok) {
      await response.body?.cancel();
      throw failureFor(response.status);
    }
    const token = await response.json() as { access_token: string; expires_in: number };
    cachedToken = {
      value: token.access_token,
      // Refresh early so an in-flight IGDB request never uses an expired token.
      expiresAt: startedAt +
        Math.max(token.expires_in - TOKEN_REFRESH_MARGIN_SECONDS, 60) * 1_000,
    };
    return token.access_token;
  }

  async function accessToken(): Promise<string> {
    if (cachedToken && cachedToken.expiresAt > now()) return cachedToken.value;
    pendingToken ??= requestToken().finally(() => {
      pendingToken = null;
    });
    return await pendingToken;
  }

  return {
    async request<T>(query: IgdbQuery): Promise<T[]> {
      const { clientId } = credentials();
      const token = await accessToken();
      const response = await fetchWithRetry(`${IGDB_API_URL}/${query.endpoint}`, {
        method: "POST",
        headers: {
          Accept: "application/json",
          "Client-ID": clientId,
          Authorization: `Bearer ${token}`,
        },
        body: query.body,
      });
      if (response.status === 401) {
        // Token revoked early: drop it so the next request fetches a new one.
        cachedToken = null;
      }
      if (!response.ok) {
        await response.body?.cancel();
        throw failureFor(response.status);
      }
      return await response.json() as T[];
    },
  };
}

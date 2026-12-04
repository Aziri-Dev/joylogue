// The IGDB proxy request handler shared by `igdb` (Prod) and `igdb-dev` (Dev).
// Not an open proxy: only the allowlisted GET routes below are served, every
// parameter is validated, and queries are built on the server.

import { createIgdbClient, type IgdbClient, UpstreamError } from "./igdb-client.ts";
import {
  type GameRecommendation,
  type GameSearchResult,
  type IgdbGame,
  type IgdbGameTimeToBeat,
  normalizeEstimatedPlaytime,
  normalizeGame,
  normalizePlaytime,
  normalizeRecommendation,
} from "./normalize.ts";
import {
  buildGameDetailQuery,
  buildGamePlaytimeQuery,
  buildGenreQuery,
  buildPlatformQuery,
  buildPlaytimesQuery,
  buildRecommendationsQuery,
  buildSearchQuery,
  buildUpcomingQuery,
} from "./queries.ts";
import {
  validateGameId,
  validateGenre,
  validatePlatform,
  validatePlaytimes,
  validateRecommendations,
  validateSearch,
  validateUpcoming,
} from "./validation.ts";

export type ErrorCode =
  | "bad_request"
  | "unauthorized"
  | "not_found"
  | "method_not_allowed"
  | "rate_limited"
  | "upstream_timeout"
  | "upstream_error";

export type AuthMode =
  | { kind: "gateway-jwt" }
  | { kind: "apikey"; acceptedKeys: () => readonly string[] };

export type HandlerOptions = {
  /** The deployed function name, stripped from the request path. */
  functionName: string;
  client?: IgdbClient;
  /**
   * How the `apikey` header is checked (see README "Auth"):
   * - `gateway-jwt` (default; legacy anon JWT, deployed with verify_jwt on): the
   *   Supabase gateway has already verified the Bearer JWT, so `apikey` must be
   *   present and equal to that verified token.
   * - `apikey` (only `sb_publishable_…` keys, deployed with --no-verify-jwt):
   *   `apikey` must equal one of the accepted public keys.
   */
  auth?: AuthMode;
  now?: () => number;
  log?: (entry: { route: string; status: number; ms: number }) => void;
};

type RouteContext = { params: URLSearchParams; segment: string };
type RouteResult = { status: number; body: unknown; cacheSeconds?: number };

type Route = {
  /** Template used for logging, never the concrete path or query. */
  template: string;
  pattern: RegExp;
  run: (client: IgdbClient, context: RouteContext, nowMs: number) => Promise<RouteResult>;
};

const SEGMENT = "([^/]+)";

function error(status: number, code: ErrorCode, message: string): RouteResult {
  return { status, body: { error: message, code } };
}

const ROUTES: readonly Route[] = [
  {
    template: "/search",
    pattern: /^\/search$/,
    async run(client, { params }) {
      const input = validateSearch(params);
      if (!input.ok) return error(400, "bad_request", input.error);
      const games = await client.request<IgdbGame>(buildSearchQuery(input.value));
      return { status: 200, body: { games: games.map(normalizeGame) }, cacheSeconds: 300 };
    },
  },
  {
    template: "/games/:id",
    pattern: new RegExp(`^/games/${SEGMENT}$`),
    async run(client, { segment }) {
      const gameId = validateGameId(segment);
      if (!gameId.ok) return error(400, "bad_request", gameId.error);
      const [game] = await client.request<IgdbGame>(buildGameDetailQuery(gameId.value));
      if (!game) return error(404, "not_found", "Game not found");
      let estimatedPlaytime: GameSearchResult["estimatedPlaytime"] = null;
      try {
        const [record] = await client.request<IgdbGameTimeToBeat>(
          buildGamePlaytimeQuery(gameId.value),
        );
        estimatedPlaytime = normalizeEstimatedPlaytime(record);
      } catch {
        // Playtime is optional; a failure here never fails the detail request.
      }
      return {
        status: 200,
        body: { ...normalizeGame(game), estimatedPlaytime },
        cacheSeconds: 3_600,
      };
    },
  },
  {
    template: "/genre/:id",
    pattern: new RegExp(`^/genre/${SEGMENT}$`),
    async run(client, { segment, params }) {
      const input = validateGenre(segment, params);
      if (input === null) return error(404, "not_found", "Genre not found");
      if (!input.ok) return error(400, "bad_request", input.error);
      const games = await client.request<IgdbGame>(buildGenreQuery(input.value));
      return { status: 200, body: { games: games.map(normalizeGame) }, cacheSeconds: 300 };
    },
  },
  {
    template: "/platform/:slug",
    pattern: new RegExp(`^/platform/${SEGMENT}$`),
    async run(client, { segment, params }) {
      const input = validatePlatform(segment, params);
      if (input === null) return error(404, "not_found", "Platform not found");
      if (!input.ok) return error(400, "bad_request", input.error);
      const games = await client.request<IgdbGame>(buildPlatformQuery(input.value));
      return { status: 200, body: { games: games.map(normalizeGame) }, cacheSeconds: 300 };
    },
  },
  {
    template: "/upcoming",
    pattern: /^\/upcoming$/,
    async run(client, { params }, nowMs) {
      const input = validateUpcoming(params);
      if (!input.ok) return error(400, "bad_request", input.error);
      const games = await client.request<IgdbGame>(
        buildUpcomingQuery(input.value, nowMs / 1_000),
      );
      return { status: 200, body: { games: games.map(normalizeGame) }, cacheSeconds: 900 };
    },
  },
  {
    template: "/recommendations/:id",
    pattern: new RegExp(`^/recommendations/${SEGMENT}$`),
    async run(client, { segment, params }) {
      const input = validateRecommendations(segment, params);
      if (!input.ok) return error(400, "bad_request", input.error);
      const [game] = await client.request<IgdbGame>(buildRecommendationsQuery(input.value));
      const games: GameRecommendation[] = (game?.similar_games ?? [])
        .slice(0, input.value.limit)
        .map(normalizeRecommendation);
      return { status: 200, body: { games }, cacheSeconds: 900 };
    },
  },
  {
    template: "/playtimes",
    pattern: /^\/playtimes$/,
    async run(client, { params }) {
      const input = validatePlaytimes(params);
      if (!input.ok) return error(400, "bad_request", input.error);
      const records = await client.request<IgdbGameTimeToBeat>(
        buildPlaytimesQuery(input.value),
      );
      return {
        status: 200,
        body: { playtimes: records.map(normalizePlaytime) },
        cacheSeconds: 900,
      };
    },
  },
];

/** Strips `/functions/v1` and `/<functionName>` from the request path. */
export function routePath(pathname: string, functionName: string): string {
  let path = pathname.replace(/^\/functions\/v1(?=\/|$)/, "");
  const prefix = `/${functionName}`;
  if (path === prefix || path.startsWith(`${prefix}/`)) path = path.slice(prefix.length);
  if (path.length > 1 && path.endsWith("/")) path = path.slice(0, -1);
  return path || "/";
}

export function matchRoute(path: string): { route: Route; segment: string } | null {
  for (const route of ROUTES) {
    const match = route.pattern.exec(path);
    if (match) {
      let segment = match[1] ?? "";
      try {
        segment = decodeURIComponent(segment);
      } catch {
        segment = "";
      }
      return { route, segment };
    }
  }
  return null;
}

function timingSafeEqual(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let diff = 0;
  for (let index = 0; index < left.length; index += 1) {
    diff |= left.charCodeAt(index) ^ right.charCodeAt(index);
  }
  return diff === 0;
}

function upstreamFailure(failure: unknown): RouteResult {
  if (failure instanceof UpstreamError) {
    switch (failure.kind) {
      case "rate_limited":
        return error(429, "rate_limited", "IGDB rate limit reached, try again shortly");
      case "timeout":
        return error(504, "upstream_timeout", "IGDB request timed out");
      case "not_configured":
        return error(500, "upstream_error", "The proxy is not configured");
      case "error":
        return error(502, "upstream_error", "IGDB request failed");
    }
  }
  return error(502, "upstream_error", "IGDB request failed");
}

function respond(result: RouteResult, extraHeaders: HeadersInit = {}): Response {
  const headers = new Headers(extraHeaders);
  headers.set("Content-Type", "application/json; charset=utf-8");
  headers.set(
    "Cache-Control",
    result.status === 200 && result.cacheSeconds
      ? `public, max-age=${result.cacheSeconds}`
      : "no-store",
  );
  return new Response(JSON.stringify(result.body), { status: result.status, headers });
}

function bearerToken(request: Request): string | null {
  const match = /^Bearer\s+(.+)$/i.exec(request.headers.get("authorization") ?? "");
  return match ? match[1].trim() : null;
}

/** True when the request carries an acceptable public `apikey`. */
export function isAuthorized(request: Request, auth: AuthMode): boolean {
  const apiKey = request.headers.get("apikey");
  if (!apiKey) return false;
  switch (auth.kind) {
    case "gateway-jwt": {
      const bearer = bearerToken(request);
      return bearer !== null && timingSafeEqual(bearer, apiKey);
    }
    case "apikey":
      return auth.acceptedKeys().some((key) => timingSafeEqual(key, apiKey));
  }
}

export function createHandler(options: HandlerOptions): (request: Request) => Promise<Response> {
  const client = options.client ?? createIgdbClient();
  const auth: AuthMode = options.auth ?? { kind: "gateway-jwt" };
  const now = options.now ?? (() => Date.now());
  // Only route template, status and duration are logged: no query strings, no IPs.
  const log = options.log ?? ((entry) => console.log(JSON.stringify(entry)));

  return async (request: Request): Promise<Response> => {
    const startedAt = now();
    let template = "unknown";
    let result: RouteResult;
    let headers: HeadersInit = {};

    try {
      const url = new URL(request.url);
      const matched = matchRoute(routePath(url.pathname, options.functionName));

      if (!isAuthorized(request, auth)) {
        result = error(401, "unauthorized", "A valid apikey header is required");
      } else if (matched === null) {
        result = error(404, "not_found", "Not found");
      } else {
        template = matched.route.template;
        if (request.method !== "GET") {
          headers = { Allow: "GET" };
          result = error(405, "method_not_allowed", "Only GET is supported");
        } else {
          try {
            result = await matched.route.run(
              client,
              { params: url.searchParams, segment: matched.segment },
              startedAt,
            );
          } catch (failure) {
            result = upstreamFailure(failure);
          }
        }
      }
    } catch {
      result = error(400, "bad_request", "Malformed request");
    }

    log({ route: template, status: result.status, ms: Math.round(now() - startedAt) });
    return respond(result, headers);
  };
}

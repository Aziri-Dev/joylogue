// Parameter validation for every allowlisted route. The client never sends
// Apicalypse; it sends plain parameters that are validated here and turned
// into queries by ./queries.ts.

import { isGenreId, platformIdsForSlug } from "./catalog.ts";

export type Validated<T> = { ok: true; value: T } | { ok: false; error: string };

export const LIMITS = {
  maxQueryLength: 80,
  minLimit: 1,
  maxLimit: 20,
  maxOffset: 5_000,
  minDays: 30,
  maxDays: 365,
  maxPlaytimeIds: 20,
} as const;

export const DEFAULTS = {
  searchLimit: 8,
  browseLimit: 12,
  upcomingLimit: 12,
  upcomingDays: 365,
  recommendationsLimit: 10,
} as const;

export type SearchParams = { query: string; limit: number; offset: number };
export type BrowseParams = { query: string; limit: number; offset: number };
export type GenreParams = BrowseParams & { genreId: number };
export type PlatformParams = BrowseParams & {
  slug: string;
  platformIds: readonly number[];
};
export type UpcomingParams = { limit: number; days: number };
export type RecommendationsParams = { gameId: number; limit: number };
export type PlaytimesParams = { gameIds: number[] };

const ok = <T>(value: T): Validated<T> => ({ ok: true, value });
const fail = <T>(error: string): Validated<T> => ({ ok: false, error });

// deno-lint-ignore no-control-regex
const CONTROL_CHARACTERS = /[\u0000-\u001f\u007f]/;
const POSITIVE_INTEGER = /^[1-9][0-9]{0,15}$/;
const NON_NEGATIVE_INTEGER = /^(0|[1-9][0-9]{0,15})$/;

/** Parses a path segment or parameter as a positive safe integer. */
export function parsePositiveInteger(raw: string | null | undefined): number | null {
  if (raw == null || !POSITIVE_INTEGER.test(raw)) return null;
  const value = Number(raw);
  return Number.isSafeInteger(value) ? value : null;
}

function parseBoundedInteger(
  params: URLSearchParams,
  name: string,
  fallback: number,
  min: number,
  max: number,
): Validated<number> {
  const raw = params.get(name);
  if (raw === null) return ok(fallback);
  if (!NON_NEGATIVE_INTEGER.test(raw)) {
    return fail(`${name} must be an integer between ${min} and ${max}`);
  }
  const value = Number(raw);
  if (!Number.isSafeInteger(value) || value < min || value > max) {
    return fail(`${name} must be an integer between ${min} and ${max}`);
  }
  return ok(value);
}

function parseQuery(params: URLSearchParams, required: boolean): Validated<string> {
  const query = (params.get("q") ?? "").trim();
  if (required && query.length === 0) return fail("A search query is required");
  if (query.length > LIMITS.maxQueryLength) {
    return fail(`Search query must be ${LIMITS.maxQueryLength} characters or fewer`);
  }
  if (CONTROL_CHARACTERS.test(query)) return fail("Search query contains invalid characters");
  return ok(query);
}

function parsePaging(params: URLSearchParams, defaultLimit: number) {
  const limit = parseBoundedInteger(
    params,
    "limit",
    defaultLimit,
    LIMITS.minLimit,
    LIMITS.maxLimit,
  );
  if (!limit.ok) return limit;
  const offset = parseBoundedInteger(params, "offset", 0, 0, LIMITS.maxOffset);
  if (!offset.ok) return offset;
  return ok({ limit: limit.value, offset: offset.value });
}

export function validateSearch(params: URLSearchParams): Validated<SearchParams> {
  const query = parseQuery(params, true);
  if (!query.ok) return fail(query.error);
  const paging = parsePaging(params, DEFAULTS.searchLimit);
  if (!paging.ok) return fail(paging.error);
  return ok({ query: query.value, ...paging.value });
}

function validateBrowse(params: URLSearchParams): Validated<BrowseParams> {
  const query = parseQuery(params, false);
  if (!query.ok) return fail(query.error);
  const paging = parsePaging(params, DEFAULTS.browseLimit);
  if (!paging.ok) return fail(paging.error);
  return ok({ query: query.value, ...paging.value });
}

/** Returns `null` when the genre is not allowlisted (→ 404). */
export function validateGenre(
  rawId: string,
  params: URLSearchParams,
): Validated<GenreParams> | null {
  const genreId = parsePositiveInteger(rawId);
  if (genreId === null || !isGenreId(genreId)) return null;
  const browse = validateBrowse(params);
  if (!browse.ok) return fail(browse.error);
  return ok({ ...browse.value, genreId });
}

/** Returns `null` when the platform slug is not allowlisted (→ 404). */
export function validatePlatform(
  slug: string,
  params: URLSearchParams,
): Validated<PlatformParams> | null {
  const platformIds = platformIdsForSlug(slug);
  if (platformIds === null) return null;
  const browse = validateBrowse(params);
  if (!browse.ok) return fail(browse.error);
  return ok({ ...browse.value, slug, platformIds });
}

export function validateUpcoming(params: URLSearchParams): Validated<UpcomingParams> {
  const limit = parseBoundedInteger(
    params,
    "limit",
    DEFAULTS.upcomingLimit,
    LIMITS.minLimit,
    LIMITS.maxLimit,
  );
  if (!limit.ok) return fail(limit.error);
  const days = parseBoundedInteger(
    params,
    "days",
    DEFAULTS.upcomingDays,
    LIMITS.minDays,
    LIMITS.maxDays,
  );
  if (!days.ok) return fail(days.error);
  return ok({ limit: limit.value, days: days.value });
}

export function validateGameId(rawId: string): Validated<number> {
  const gameId = parsePositiveInteger(rawId);
  return gameId === null ? fail("A valid game ID is required") : ok(gameId);
}

export function validateRecommendations(
  rawId: string,
  params: URLSearchParams,
): Validated<RecommendationsParams> {
  const gameId = validateGameId(rawId);
  if (!gameId.ok) return fail(gameId.error);
  const limit = parseBoundedInteger(
    params,
    "limit",
    DEFAULTS.recommendationsLimit,
    LIMITS.minLimit,
    LIMITS.maxLimit,
  );
  if (!limit.ok) return fail(limit.error);
  return ok({ gameId: gameId.value, limit: limit.value });
}

export function validatePlaytimes(params: URLSearchParams): Validated<PlaytimesParams> {
  const raw = params.get("ids") ?? "";
  if (raw.trim().length === 0) return fail("At least one valid game ID is required");
  const parts = raw.split(",").map((part) => part.trim());
  const gameIds: number[] = [];
  for (const part of parts) {
    const id = parsePositiveInteger(part);
    if (id === null) return fail("ids must be a comma-separated list of positive integers");
    if (!gameIds.includes(id)) gameIds.push(id);
  }
  if (gameIds.length > LIMITS.maxPlaytimeIds) {
    return fail(`A maximum of ${LIMITS.maxPlaytimeIds} game IDs is allowed`);
  }
  return ok({ gameIds });
}

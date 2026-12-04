// Apicalypse query builders, ported from ../../../../server/igdb.ts.
// They only accept already-validated parameters (see ./validation.ts).

import type {
  GenreParams,
  PlatformParams,
  PlaytimesParams,
  RecommendationsParams,
  SearchParams,
  UpcomingParams,
} from "./validation.ts";

export type IgdbEndpoint = "games" | "game_time_to_beats";
export type IgdbQuery = { endpoint: IgdbEndpoint; body: string };

const LIST_FIELDS =
  "fields id,name,slug,summary,first_release_date,cover.url,platforms.name,genres.name,game_modes.name;";

const DETAIL_FIELDS =
  "fields id,name,slug,summary,first_release_date,cover.url,platforms.name,genres.name,game_modes.name," +
  "screenshots.url,videos.name,videos.video_id,involved_companies.company.name," +
  "involved_companies.developer,involved_companies.publisher,websites.url,websites.type.type;";

const RECOMMENDATION_FIELDS = "fields " + [
  "id",
  "name",
  "slug",
  "summary",
  "first_release_date",
  "cover.url",
  "platforms.name",
  "genres.name",
  "game_modes.name",
  "artworks.url",
  "artworks.width",
  "artworks.height",
  "screenshots.url",
].map((field) => `similar_games.${field}`).join(",") + ";";

const PLAYTIME_FIELDS = "fields game_id,hastily,normally,completely,count;";

/** Escapes a user-supplied term for use inside an Apicalypse string literal. */
export function escapeSearchTerm(value: string): string {
  return value.replaceAll("\\", "\\\\").replaceAll('"', '\\"');
}

function assertPositiveIntegers(values: readonly number[]): void {
  for (const value of values) {
    if (!Number.isSafeInteger(value) || value < 1) {
      throw new RangeError("Expected positive integer ids");
    }
  }
}

function games(parts: string[]): IgdbQuery {
  return { endpoint: "games", body: parts.join(" ") };
}

export function buildSearchQuery({ query, limit, offset }: SearchParams): IgdbQuery {
  return games([
    `search "${escapeSearchTerm(query)}";`,
    LIST_FIELDS,
    "where version_parent = null;",
    `limit ${limit};`,
    `offset ${offset};`,
  ]);
}

function buildBrowseQuery(
  filter: string,
  { query, limit, offset }: { query: string; limit: number; offset: number },
): IgdbQuery {
  const hasQuery = query.length > 0;
  return games([
    ...(hasQuery ? [`search "${escapeSearchTerm(query)}";`] : []),
    LIST_FIELDS,
    `where ${filter} & version_parent = null & cover != null & total_rating_count > 0;`,
    ...(hasQuery ? [] : ["sort total_rating_count desc;"]),
    `limit ${limit};`,
    `offset ${offset};`,
  ]);
}

export function buildGenreQuery(params: GenreParams): IgdbQuery {
  assertPositiveIntegers([params.genreId]);
  return buildBrowseQuery(`genres = (${params.genreId})`, params);
}

export function buildPlatformQuery(params: PlatformParams): IgdbQuery {
  const ids = [...new Set(params.platformIds)].slice(0, 30);
  assertPositiveIntegers(ids);
  return buildBrowseQuery(`platforms = (${ids.join(",")})`, params);
}

export function buildUpcomingQuery(
  { limit, days }: UpcomingParams,
  nowSeconds: number,
): IgdbQuery {
  const now = Math.floor(nowSeconds);
  const windowEnd = now + days * 24 * 60 * 60;
  return games([
    LIST_FIELDS,
    `where first_release_date > ${now} & first_release_date < ${windowEnd} & cover != null & hypes >= 20 & game_type = 0 & version_parent = null;`,
    "sort first_release_date asc;",
    `limit ${limit};`,
  ]);
}

export function buildGameDetailQuery(gameId: number): IgdbQuery {
  assertPositiveIntegers([gameId]);
  return games([DETAIL_FIELDS, `where id = ${gameId};`, "limit 1;"]);
}

export function buildRecommendationsQuery({ gameId }: RecommendationsParams): IgdbQuery {
  assertPositiveIntegers([gameId]);
  return games([RECOMMENDATION_FIELDS, `where id = ${gameId};`, "limit 1;"]);
}

export function buildPlaytimesQuery({ gameIds }: PlaytimesParams): IgdbQuery {
  assertPositiveIntegers(gameIds);
  return {
    endpoint: "game_time_to_beats",
    body: [
      PLAYTIME_FIELDS,
      `where game_id = (${gameIds.join(",")});`,
      `limit ${gameIds.length};`,
    ].join(" "),
  };
}

export function buildGamePlaytimeQuery(gameId: number): IgdbQuery {
  assertPositiveIntegers([gameId]);
  return {
    endpoint: "game_time_to_beats",
    body: `${PLAYTIME_FIELDS} where game_id = ${gameId}; limit 1;`,
  };
}

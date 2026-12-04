import { assertEquals, assertStringIncludes, assertThrows } from "jsr:@std/assert@1";
import {
  buildGameDetailQuery,
  buildGamePlaytimeQuery,
  buildGenreQuery,
  buildPlatformQuery,
  buildPlaytimesQuery,
  buildRecommendationsQuery,
  buildSearchQuery,
  buildUpcomingQuery,
  escapeSearchTerm,
} from "../_shared/queries.ts";

const LIST_FIELDS =
  "fields id,name,slug,summary,first_release_date,cover.url,platforms.name,genres.name,game_modes.name;";

Deno.test("escapes backslashes and quotes", () => {
  assertEquals(escapeSearchTerm('a"b\\c'), 'a\\"b\\\\c');
});

Deno.test("search query matches the Expo query", () => {
  assertEquals(buildSearchQuery({ query: "hades", limit: 3, offset: 6 }), {
    endpoint: "games",
    body: `search "hades"; ${LIST_FIELDS} where version_parent = null; limit 3; offset 6;`,
  });
});

Deno.test("search query cannot break out of the string literal", () => {
  const { body } = buildSearchQuery({
    query: 'x"; fields *; where id = 1; "',
    limit: 1,
    offset: 0,
  });
  assertStringIncludes(body, 'search "x\\"; fields *; where id = 1; \\"";');
});

Deno.test("genre query sorts by rating count without a search term", () => {
  assertEquals(
    buildGenreQuery({ genreId: 31, query: "", limit: 12, offset: 0 }).body,
    `${LIST_FIELDS} where genres = (31) & version_parent = null & cover != null & total_rating_count > 0; sort total_rating_count desc; limit 12; offset 0;`,
  );
});

Deno.test("genre query with a search term does not sort", () => {
  assertEquals(
    buildGenreQuery({ genreId: 31, query: "zelda", limit: 5, offset: 10 }).body,
    `search "zelda"; ${LIST_FIELDS} where genres = (31) & version_parent = null & cover != null & total_rating_count > 0; limit 5; offset 10;`,
  );
});

Deno.test("platform query de-duplicates ids", () => {
  const { body } = buildPlatformQuery({
    slug: "retro",
    platformIds: [4, 18, 4],
    query: "",
    limit: 12,
    offset: 0,
  });
  assertStringIncludes(body, "where platforms = (4,18) & version_parent = null");
});

Deno.test("upcoming query uses the release window", () => {
  const now = 1_800_000_000;
  assertEquals(
    buildUpcomingQuery({ limit: 12, days: 30 }, now + 0.9).body,
    `${LIST_FIELDS} where first_release_date > ${now} & first_release_date < ${
      now + 30 * 86_400
    } & cover != null & hypes >= 20 & game_type = 0 & version_parent = null; sort first_release_date asc; limit 12;`,
  );
});

Deno.test("detail query includes media, companies and websites", () => {
  const { endpoint, body } = buildGameDetailQuery(1942);
  assertEquals(endpoint, "games");
  for (
    const field of [
      "screenshots.url",
      "videos.video_id",
      "involved_companies.company.name",
      "websites.type.type",
    ]
  ) {
    assertStringIncludes(body, field);
  }
  assertStringIncludes(body, "where id = 1942; limit 1;");
});

Deno.test("recommendations query reads similar games with artworks", () => {
  const { body } = buildRecommendationsQuery({ gameId: 1942, limit: 10 });
  assertStringIncludes(body, "similar_games.artworks.width");
  assertStringIncludes(body, "where id = 1942; limit 1;");
});

Deno.test("playtimes queries hit game_time_to_beats", () => {
  assertEquals(buildPlaytimesQuery({ gameIds: [1, 2] }), {
    endpoint: "game_time_to_beats",
    body: "fields game_id,hastily,normally,completely,count; where game_id = (1,2); limit 2;",
  });
  assertEquals(buildGamePlaytimeQuery(7).endpoint, "game_time_to_beats");
});

Deno.test("builders refuse unvalidated ids", () => {
  assertThrows(() => buildGameDetailQuery(0));
  assertThrows(() => buildPlaytimesQuery({ gameIds: [1, -2] }));
  assertThrows(() => buildGenreQuery({ genreId: 1.5, query: "", limit: 1, offset: 0 }));
});

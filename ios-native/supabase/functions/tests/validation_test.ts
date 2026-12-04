import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  parsePositiveInteger,
  validateGameId,
  validateGenre,
  validatePlatform,
  validatePlaytimes,
  validateRecommendations,
  validateSearch,
  validateUpcoming,
} from "../_shared/validation.ts";

const params = (query: Record<string, string>) => new URLSearchParams(query);

Deno.test("search requires a non-empty query", () => {
  assertEquals(validateSearch(params({})).ok, false);
  assertEquals(validateSearch(params({ q: "   " })).ok, false);
});

Deno.test("search trims and applies defaults", () => {
  assertEquals(validateSearch(params({ q: "  hades " })), {
    ok: true,
    value: { query: "hades", limit: 8, offset: 0 },
  });
});

Deno.test("search accepts 80 characters and rejects 81", () => {
  assert(validateSearch(params({ q: "a".repeat(80) })).ok);
  assertEquals(validateSearch(params({ q: "a".repeat(81) })).ok, false);
});

Deno.test("search rejects control characters", () => {
  assertEquals(validateSearch(params({ q: "hades\u0000" })).ok, false);
  assertEquals(validateSearch(params({ q: "ha\ndes" })).ok, false);
});

Deno.test("search keeps quotes for the builder to escape", () => {
  const result = validateSearch(params({ q: 'say "hi"; fields *;' }));
  assert(result.ok);
  assertEquals(result.value.query, 'say "hi"; fields *;');
});

Deno.test("limit must be an integer within 1–20", () => {
  for (const limit of ["1", "20"]) assert(validateSearch(params({ q: "x", limit })).ok);
  for (const limit of ["0", "21", "-1", "1.5", "abc", "", "1e1"]) {
    assertEquals(validateSearch(params({ q: "x", limit })).ok, false, limit);
  }
});

Deno.test("offset must be an integer within 0–5000", () => {
  for (const offset of ["0", "5000"]) assert(validateSearch(params({ q: "x", offset })).ok);
  for (const offset of ["-1", "5001", "x"]) {
    assertEquals(validateSearch(params({ q: "x", offset })).ok, false, offset);
  }
});

Deno.test("positive integers reject zero, signs, decimals and huge values", () => {
  assertEquals(parsePositiveInteger("1942"), 1942);
  for (const raw of ["0", "-1", "+1", "1.0", "01", " 1", "99999999999999999", null]) {
    assertEquals(parsePositiveInteger(raw), null, String(raw));
  }
});

Deno.test("game id validation", () => {
  assertEquals(validateGameId("1942"), { ok: true, value: 1942 });
  assertEquals(validateGameId("abc").ok, false);
});

Deno.test("genre must be allowlisted", () => {
  assertEquals(validateGenre("31", params({})), {
    ok: true,
    value: { genreId: 31, query: "", limit: 12, offset: 0 },
  });
  assertEquals(validateGenre("1", params({})), null);
  assertEquals(validateGenre("abc", params({})), null);
  assertEquals(validateGenre("31", params({ q: "a".repeat(81) }))?.ok, false);
});

Deno.test("platform slug must be allowlisted and maps to ids", () => {
  const result = validatePlatform("xbox", params({ limit: "5" }));
  assert(result?.ok);
  assertEquals(result.value.platformIds, [169, 49, 12, 11]);
  assertEquals(result.value.limit, 5);
  assertEquals(validatePlatform("gameboy", params({})), null);
  assertEquals(validatePlatform("__proto__", params({})), null);
  assertEquals(validatePlatform("constructor", params({})), null);
});

Deno.test("upcoming days must be within 30–365", () => {
  assertEquals(validateUpcoming(params({})), { ok: true, value: { limit: 12, days: 365 } });
  assert(validateUpcoming(params({ days: "30" })).ok);
  assertEquals(validateUpcoming(params({ days: "29" })).ok, false);
  assertEquals(validateUpcoming(params({ days: "366" })).ok, false);
});

Deno.test("recommendations validate id and limit", () => {
  assertEquals(validateRecommendations("1942", params({})), {
    ok: true,
    value: { gameId: 1942, limit: 10 },
  });
  assertEquals(validateRecommendations("0", params({})).ok, false);
  assertEquals(validateRecommendations("1942", params({ limit: "21" })).ok, false);
});

Deno.test("playtimes accept 1–20 unique positive ids", () => {
  assertEquals(validatePlaytimes(params({ ids: "1,2, 2,3" })), {
    ok: true,
    value: { gameIds: [1, 2, 3] },
  });
  assertEquals(validatePlaytimes(params({})).ok, false);
  assertEquals(validatePlaytimes(params({ ids: "1,x" })).ok, false);
  assertEquals(validatePlaytimes(params({ ids: "1,,2" })).ok, false);
  const twenty = Array.from({ length: 20 }, (_, index) => index + 1).join(",");
  const twentyOne = Array.from({ length: 21 }, (_, index) => index + 1).join(",");
  assert(validatePlaytimes(params({ ids: twenty })).ok);
  assertEquals(validatePlaytimes(params({ ids: twentyOne })).ok, false);
});

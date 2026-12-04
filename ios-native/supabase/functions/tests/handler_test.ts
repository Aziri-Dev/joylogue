import { assert, assertEquals } from "jsr:@std/assert@1";
import { createHandler, isAuthorized, routePath } from "../_shared/handler.ts";
import { createIgdbClient, type FetchLike, retryDelayMs } from "../_shared/igdb-client.ts";
import type { IgdbQuery } from "../_shared/queries.ts";

const BASE = "https://example.supabase.co/functions/v1/igdb-dev";
const KEY = "public-anon-key";

type Logged = { route: string; status: number; ms: number };

function makeHandler(responses: Record<string, unknown[]> = {}) {
  const requests: IgdbQuery[] = [];
  const logs: Logged[] = [];
  const handler = createHandler({
    functionName: "igdb-dev",
    auth: { kind: "apikey", acceptedKeys: () => [KEY] },
    log: (entry) => logs.push(entry),
    client: {
      request<T>(query: IgdbQuery): Promise<T[]> {
        requests.push(query);
        return Promise.resolve((responses[query.endpoint] ?? []) as T[]);
      },
    },
  });
  return { handler, requests, logs };
}

const get = (path: string, init: RequestInit = {}) =>
  new Request(`${BASE}${path}`, { headers: { apikey: KEY }, ...init });

Deno.test("routePath strips the function prefix", () => {
  assertEquals(routePath("/igdb-dev/search", "igdb-dev"), "/search");
  assertEquals(routePath("/functions/v1/igdb/games/1/", "igdb"), "/games/1");
  assertEquals(routePath("/igdb", "igdb"), "/");
});

Deno.test("search returns normalized games", async () => {
  const { handler, requests } = makeHandler({
    games: [{ id: 1, name: "Hades", cover: { url: "//images.igdb.com/t_thumb/a.jpg" } }],
  });
  const response = await handler(get("/search?q=hades&limit=3"));
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.games[0].coverUrl, "https://images.igdb.com/t_cover_big/a.jpg");
  assertEquals(body.games[0].platforms, []);
  assertEquals(requests.length, 1);
});

Deno.test("empty q is a 400 bad_request", async () => {
  const { handler, requests } = makeHandler();
  const response = await handler(get("/search?q="));
  assertEquals(response.status, 400);
  assertEquals((await response.json()).code, "bad_request");
  assertEquals(requests.length, 0);
});

Deno.test("unknown paths are 404", async () => {
  const { handler } = makeHandler();
  for (const path of ["/", "/nope", "/search/extra", "/games", "/raw"]) {
    const response = await handler(get(path));
    assertEquals(response.status, 404, path);
    await response.body?.cancel();
  }
});

Deno.test("unknown genre and platform are 404", async () => {
  const { handler } = makeHandler();
  assertEquals((await handler(get("/genre/1"))).status, 404);
  assertEquals((await handler(get("/platform/dreamcast2"))).status, 404);
});

Deno.test("non-GET methods are 405 with Allow: GET", async () => {
  const { handler } = makeHandler();
  for (const method of ["POST", "PUT", "DELETE", "PATCH"]) {
    const response = await handler(get("/search?q=hades", { method, body: "fields *;" }));
    assertEquals(response.status, 405, method);
    assertEquals(response.headers.get("allow"), "GET");
    await response.body?.cancel();
  }
});

Deno.test("missing or wrong apikey is 401", async () => {
  const { handler } = makeHandler();
  const missing = await handler(new Request(`${BASE}/search?q=hades`));
  assertEquals(missing.status, 401);
  await missing.body?.cancel();
  const wrong = await handler(new Request(`${BASE}/search?q=hades`, { headers: { apikey: "x" } }));
  assertEquals(wrong.status, 401);
  await wrong.body?.cancel();
});

Deno.test("detail returns 404 when IGDB has no game", async () => {
  const { handler } = makeHandler({ games: [] });
  const response = await handler(get("/games/123"));
  assertEquals(response.status, 404);
  assertEquals((await response.json()).code, "not_found");
});

Deno.test("detail tolerates a playtime failure", async () => {
  const handler = createHandler({
    functionName: "igdb-dev",
    auth: { kind: "apikey", acceptedKeys: () => [KEY] },
    log: () => {},
    client: {
      request<T>(query: IgdbQuery): Promise<T[]> {
        if (query.endpoint === "game_time_to_beats") return Promise.reject(new Error("boom"));
        return Promise.resolve([{ id: 7, name: "Game" }] as T[]);
      },
    },
  });
  const response = await handler(get("/games/7"));
  assertEquals(response.status, 200);
  assertEquals((await response.json()).estimatedPlaytime, null);
});

Deno.test("logs contain only template, status and duration", async () => {
  const { handler, logs } = makeHandler();
  await (await handler(get("/games/42?secret=1"))).body?.cancel();
  assertEquals(Object.keys(logs[0]).sort(), ["ms", "route", "status"]);
  assertEquals(logs[0].route, "/games/:id");
  assert(!JSON.stringify(logs).includes("42"));
});

Deno.test("retry delay honours Retry-After up to 2 s, else 300 ms·2ⁿ", () => {
  assertEquals(retryDelayMs("1", 0), 1_000);
  assertEquals(retryDelayMs("10", 0), 2_000);
  assertEquals(retryDelayMs(null, 0), 300);
  assertEquals(retryDelayMs("abc", 1), 600);
});

function fakeUpstream(statuses: number[]) {
  const calls: string[] = [];
  let igdbIndex = 0;
  const fetch: FetchLike = (input) => {
    calls.push(input);
    if (input.includes("oauth2/token")) {
      return Promise.resolve(Response.json({ access_token: "token", expires_in: 3_600 }));
    }
    const status = statuses[Math.min(igdbIndex++, statuses.length - 1)];
    return Promise.resolve(
      status === 200 ? Response.json([{ id: 1 }]) : new Response("{}", { status }),
    );
  };
  return { fetch, calls };
}

const env = (name: string) => ({ TWITCH_CLIENT_ID: "id", TWITCH_CLIENT_SECRET: "secret" })[name];
const query: IgdbQuery = { endpoint: "games", body: "fields id;" };

Deno.test("client retries once on 5xx and caches the token", async () => {
  const upstream = fakeUpstream([503, 200, 200]);
  const client = createIgdbClient({ fetch: upstream.fetch, env, sleep: () => Promise.resolve() });
  assertEquals(await client.request(query), [{ id: 1 }]);
  assertEquals(await client.request(query), [{ id: 1 }]);
  assertEquals(upstream.calls.filter((url) => url.includes("oauth2")).length, 1);
  assertEquals(upstream.calls.filter((url) => url.includes("api.igdb.com")).length, 3);
});

Deno.test("client refreshes the token 300 s before expiry", async () => {
  const upstream = fakeUpstream([200]);
  let now = 0;
  const client = createIgdbClient({ fetch: upstream.fetch, env, now: () => now });
  await client.request(query);
  now = (3_600 - 300) * 1_000 - 1;
  await client.request(query);
  assertEquals(upstream.calls.filter((url) => url.includes("oauth2")).length, 1);
  now = (3_600 - 300) * 1_000;
  await client.request(query);
  assertEquals(upstream.calls.filter((url) => url.includes("oauth2")).length, 2);
});

Deno.test("persistent 429 maps to rate_limited", async () => {
  const upstream = fakeUpstream([429, 429]);
  const client = createIgdbClient({ fetch: upstream.fetch, env, sleep: () => Promise.resolve() });
  const handler = createHandler({
    functionName: "igdb",
    client,
    auth: { kind: "apikey", acceptedKeys: () => [KEY] },
    log: () => {},
  });
  const response = await handler(
    new Request("https://x/igdb/search?q=a", { headers: { apikey: KEY } }),
  );
  assertEquals(response.status, 429);
  assertEquals((await response.json()).code, "rate_limited");
});

Deno.test("missing Twitch secrets fail without leaking", async () => {
  const client = createIgdbClient({ fetch: fakeUpstream([200]).fetch, env: () => undefined });
  const handler = createHandler({
    functionName: "igdb",
    client,
    auth: { kind: "apikey", acceptedKeys: () => [KEY] },
    log: () => {},
  });
  const response = await handler(
    new Request("https://x/igdb/search?q=a", { headers: { apikey: KEY } }),
  );
  assertEquals(response.status, 500);
  const text = await response.text();
  assert(!text.includes("TWITCH"));
});

Deno.test("gateway-jwt mode requires apikey equal to the verified Bearer", () => {
  const auth = { kind: "gateway-jwt" } as const;
  const request = (headers: Record<string, string>) => new Request("https://x/igdb", { headers });
  assert(isAuthorized(request({ apikey: "jwt", authorization: "Bearer jwt" }), auth));
  assert(!isAuthorized(request({ authorization: "Bearer jwt" }), auth));
  assert(!isAuthorized(request({ apikey: "jwt" }), auth));
  assert(!isAuthorized(request({ apikey: "other", authorization: "Bearer jwt" }), auth));
});

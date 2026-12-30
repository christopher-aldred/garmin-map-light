import { beforeEach, expect, it } from "vitest";
import {
  makeRouteApi,
  MAX_PER_WATCH,
  type SavedRoute,
} from "../server/routes.js";

const pack = {
  name: "Walk",
  origin: [1, 2],
  route: [0, 0, 5, 5],
  turns: [],
  heights: [1000, 1012],
  roads: [],
  paths: [[0, 0, 5, 5, 0, 0, 5, 5]],
  streams: [],
  water: [],
  woods: [],
};
const saved = new Map<string, SavedRoute>();
let time = 0;
let api: ReturnType<typeof makeRouteApi>;
const call = (
  method: string,
  code: string,
  id?: string,
  body?: string,
  part = 0,
) =>
  api(
    new Request(`https://site.test/?part=${part}`, { method, body }),
    "caller",
    code,
    id,
  );
const send = async (name: string, code = "ABCDEFGH") => {
  time += 60_000;
  const body = JSON.stringify({ ...pack, name });
  return (await (await call("POST", code, undefined, body)).json()).id;
};
const routes = async (code = "ABCDEFGH") =>
  (await (await call("GET", code)).json()).routes;

beforeEach(() => {
  saved.clear();
  api = makeRouteApi(
    {
      list: async (code) =>
        [...saved.keys()]
          .filter((key) => key.startsWith(code))
          .map((key) => key.split("/")[1]),
      read: async (code, id) => saved.get(`${code}/${id}`) ?? null,
      write: async (code, id, route) => void saved.set(`${code}/${id}`, route),
      remove: async (code, id) => void saved.delete(`${code}/${id}`),
      count: async () => saved.size,
    },
    () => time,
  );
});

it("lists a watch's routes, newest first, and marks the loaded ones", async () => {
  expect(await routes()).toEqual([]);
  const first = await send("First", "abcd efgh");
  await send("Second");
  expect(await (await call("GET", "ABCDEFGH", first)).json()).toEqual({
    parts: 1,
    ...pack,
    name: "First",
  });
  expect(await routes()).toMatchObject([
    { name: "Second", metres: 7, loaded: false },
    { name: "First", metres: 7, loaded: true },
  ]);
  expect(await routes("ABCDEFGJ")).toEqual([]);
});

it("removes only the chosen route, and only for its own watch", async () => {
  const first = await send("First");
  await send("Second");
  await call("DELETE", "ABCDEFGJ", first);
  expect(await routes()).toHaveLength(2);
  await call("DELETE", "ABCDEFGH", first);
  expect(await routes()).toMatchObject([{ name: "Second" }]);
  expect((await call("GET", "ABCDEFGH", first)).status).toBe(404);
});

it("refuses bad codes, bad ids and anything that isn't a route", async () => {
  const post = async (body: string) =>
    (await call("POST", "ABCDEFGH", undefined, body)).status;
  expect((await call("GET", "../../etc")).status).toBe(400);
  expect((await call("DELETE", "ABCDEFGH", "../../x")).status).toBe(405);
  expect(await post("{")).toBe(400);
  expect(await post('{"name":"x"}')).toBe(400);
  expect(await post("x".repeat(60_001))).toBe(413);
  expect(saved.size).toBe(0);
});

it("limits routes per watch and requests per minute", async () => {
  for (let i = 0; i < MAX_PER_WATCH; i++) await send(`Route ${i}`);
  expect(await send("One more")).toBeUndefined();
  expect(saved.size).toBe(MAX_PER_WATCH);
  time += 60_000;
  for (let i = 0; i < 40; i++) await call("GET", "ABCDEFGH");
  expect((await call("GET", "ABCDEFGH")).status).toBe(429);
});

it("hands out a long route in small parts, loaded once the last is fetched", async () => {
  const long = {
    ...pack,
    route: Array.from({ length: 3000 }, (_, i) => i),
    woods: Array.from({ length: 40 }, () => Array(124).fill(1234)),
  };
  const added = await call("POST", "ABCDEFGH", undefined, JSON.stringify(long));
  const { id } = await added.json();
  const fetchPart = async (part: number) =>
    (await call("GET", "ABCDEFGH", id, undefined, part)).json();
  const { parts, ...joined } = await fetchPart(0);
  for (let part = 1; part < parts; part++) {
    expect((await routes())[0].loaded).toBe(false);
    const next = await fetchPart(part);
    expect(JSON.stringify(next).length).toBeLessThan(5000);
    for (const [key, list] of Object.entries(next))
      if (Array.isArray(list)) joined[key] = [...(joined[key] ?? []), ...list];
  }
  expect(joined).toEqual(long);
  expect((await routes())[0].loaded).toBe(true);
  expect(await fetchPart(parts)).toHaveProperty("error");
});

it("still takes a route sent without heights", async () => {
  const { heights: _, ...older } = pack;
  const response = await call(
    "POST",
    "ABCDEFGH",
    undefined,
    JSON.stringify(older),
  );
  expect(response.status).toBe(200);
});

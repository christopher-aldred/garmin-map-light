import { beforeEach, expect, it } from "vitest";
import {
  makeRouteApi,
  MAX_PER_WATCH,
  REQUESTS_PER_MINUTE,
  START_MILLIS,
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
const matchWatch = async (...on: string[]) =>
  (await call("POST", "ABCDEFGH", "watch", JSON.stringify({ on }))).json();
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
  expect(await post("x".repeat(150_001))).toBe(413);
  expect(saved.size).toBe(0);
});

it("limits routes per watch and requests per minute", async () => {
  for (let i = 0; i < MAX_PER_WATCH; i++) await send(`Route ${i}`);
  expect(await send("One more")).toBeUndefined();
  expect(saved.size).toBe(MAX_PER_WATCH);
  time += 60_000;
  for (let i = 0; i < REQUESTS_PER_MINUTE; i++) await call("GET", "ABCDEFGH");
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

it("keeps a removed route until the watch has let go of it", async () => {
  const id = await send("First");
  await call("GET", "ABCDEFGH", id);
  await call("DELETE", "ABCDEFGH", id);
  expect(await routes()).toMatchObject([{ name: "First", removing: true }]);
  expect((await call("GET", "ABCDEFGH", id)).status).toBe(404);
  expect(await matchWatch(id)).toEqual({ routes: [], remove: [id] });
  expect(await routes()).toHaveLength(1);
  expect(await matchWatch()).toEqual({ routes: [], remove: [] });
  expect(await routes()).toEqual([]);
});

it("shows what the watch says it has", async () => {
  const first = await send("First");
  const second = await send("Second");
  await call("GET", "ABCDEFGH", first);
  const { routes: missing } = await matchWatch(second, "unknown1");
  expect(missing).toMatchObject([{ id: first, loaded: false }]);
  expect(await routes()).toMatchObject([
    { name: "Second", loaded: true },
    { name: "First", loaded: false },
  ]);
  const bad = await call("POST", "ABCDEFGH", "watch", '{"on":[1]}');
  expect(bad.status).toBe(400);
});

it("doesn't count routes on their way out towards the limit", async () => {
  const id = await send("First");
  for (let i = 1; i < MAX_PER_WATCH; i++) await send(`Route ${i}`);
  await call("GET", "ABCDEFGH", id);
  await call("DELETE", "ABCDEFGH", id);
  expect(await send("One more")).toBeDefined();
});

it("hands over the far map only to a watch that asks", async () => {
  const line = [0, 0, 5, 5, 0, 0, 5, 5];
  const far = { roads: [line], paths: [], streams: [], water: [], woods: [] };
  const body = JSON.stringify({ ...pack, far });
  const { id } = await (await call("POST", "ABCDEFGH", undefined, body)).json();
  const load = async (query: string) => {
    const request = new Request(`https://site.test/?part=0${query}`);
    return (await api(request, "caller", "ABCDEFGH", id)).json();
  };
  expect(await load("&relief=1")).toEqual({ parts: 1, ...pack });
  expect(await load("&far=1")).toEqual({
    parts: 1,
    ...pack,
    far_roads: [line],
    far_paths: [],
    far_streams: [],
    far_water: [],
    far_woods: [],
  });
  const broken = JSON.stringify({ ...pack, far: { roads: [line] } });
  expect((await call("POST", "ABCDEFGH", undefined, broken)).status).toBe(400);
});

it("hands over contours and cliffs only to a watch that asks", async () => {
  const line = [0, 0, 5, 5, 0, 0, 5, 5];
  const oldRelief = { contours: [line], mainContours: [], cliffs: [line] };
  const relief = { ...oldRelief, places: [0, 10, 20] };
  const body = JSON.stringify({ ...pack, relief });
  const { id } = await (await call("POST", "ABCDEFGH", undefined, body)).json();
  const load = async (query: string) => {
    const request = new Request(`https://site.test/?part=0${query}`);
    return (await api(request, "caller", "ABCDEFGH", id)).json();
  };
  expect(await load("")).toEqual({ parts: 1, ...pack });
  expect(await load("&relief=1")).toEqual({ parts: 1, ...pack, ...relief });

  const old = JSON.stringify({ ...pack, relief: oldRelief });
  expect((await call("POST", "ABCDEFGH", undefined, old)).status).toBe(200);
  const uneven = { ...pack, relief: { ...relief, places: [0, 10] } };
  const refused = await call(
    "POST",
    "ABCDEFGH",
    undefined,
    JSON.stringify(uneven),
  );
  expect(refused.status).toBe(400);
  const broken = JSON.stringify({ ...pack, relief: { contours: [["x"]] } });
  expect((await call("POST", "ABCDEFGH", undefined, broken)).status).toBe(400);
});

const askToStart = (id: string, sport = "walk") =>
  call("POST", "ABCDEFGH", id, JSON.stringify({ sport }));
const sendLive = async (name: string) => {
  const body = JSON.stringify({ ...pack, name });
  const request = new Request("https://site.test/?live", {
    method: "POST",
    body,
  });
  return (await (await api(request, "caller", "ABCDEFGH")).json()).id;
};

it("starts a route once the watch has it, and says so", async () => {
  const other = await send("Other");
  const id = await send("Loop");
  await send("Newest");
  expect((await askToStart(id, "bike")).status).toBe(200);
  const first = await matchWatch(other);
  expect(first.start).toBeUndefined();
  expect(first.routes[0]).toMatchObject({ id, start: "waiting" });
  const { start } = await matchWatch(other, id);
  expect(start).toMatchObject({ id, sport: "bike" });
  expect((await matchWatch(other, id)).start).toEqual(start);
  const listed = (await routes()).find(
    (route: { id: string }) => route.id === id,
  );
  expect(listed.start).toBe("sent");
});

it("starts only the last route asked for, and not long afterwards", async () => {
  const [first, second] = [await send("First"), await send("Second")];
  await askToStart(first);
  await askToStart(second, "run");
  expect((await matchWatch(first, second)).start.id).toBe(second);
  time += START_MILLIS;
  expect((await matchWatch(first, second)).start).toBeUndefined();
});

it("starts a route as a hike", async () => {
  const id = await send("Loop");
  await askToStart(id, "hike");
  expect((await matchWatch(id)).start.sport).toBe("hike");
});

it("refuses to start an unknown sport or a removed route", async () => {
  const id = await send("Loop");
  expect((await askToStart(id, "swim")).status).toBe(400);
  await matchWatch(id);
  await call("DELETE", "ABCDEFGH", id);
  expect((await askToStart(id)).status).toBe(404);
});

it("keeps only the last searched route, and all the others", async () => {
  const kept = await send("Kept");
  const old = await sendLive("Pub");
  await matchWatch(kept, old);
  const latest = await sendLive("Station");
  const found = await matchWatch(kept, old);
  expect(found.remove).toEqual([old]);
  expect(found.routes.map(({ id }: { id: string }) => id)).toEqual([latest]);
});

it("offers mountaineering once a watch that has it has looked", async () => {
  const id = await send("Ridge");
  const listed = async () => (await call("GET", "ABCDEFGH")).json();
  await matchWatch(id);
  expect((await listed()).mountaineer).toBe(false);
  const body = JSON.stringify({ on: [id], mountaineer: true });
  await call("POST", "ABCDEFGH", "watch", body);
  expect((await listed()).mountaineer).toBe(true);
  await askToStart(id, "mountaineer");
  expect((await matchWatch(id)).start.sport).toBe("mountaineer");
});

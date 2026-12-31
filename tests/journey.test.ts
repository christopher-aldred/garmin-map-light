import { expect, it } from "vitest";
import {
  nearUrl,
  readPlaces,
  readRoute,
  routeUrl,
  wideUrl,
} from "../lib/journey.js";

const here = { lat: 53.38, lon: -1.47 };

const found = (name: string, kmNorth: number) => ({
  name,
  display_name: `${name}, UK`,
  lat: String(here.lat + kmNorth / 111.195),
  lon: String(here.lon),
});
const listed = (
  near: ReturnType<typeof found>[],
  wide: ReturnType<typeof found>[],
) => readPlaces(near, wide, [], here).map(({ name }) => name);

it("searches close to you, then further out", () => {
  const near = new URL(nearUrl("St Mary's & All", here)).searchParams;
  expect(near.get("q")).toBe("St Mary's & All");
  expect(near.get("viewbox")).toBe("-1.72,53.53,-1.22,53.23");
  expect(near.get("bounded")).toBe("1");
  const wide = new URL(wideUrl("Pub", here)).searchParams;
  expect(wide.get("viewbox")).toBe("-2.31,53.88,-0.63,52.88");
  expect(wide.get("bounded")).toBe("0");
});

it("lists the nearest places first, wherever they were found", () => {
  const near = [found("Far side", 9), found("Next door", 1)];
  const wide = [found("Town", 40), found("Village", 20)];
  expect(listed(near, wide)).toEqual([
    "Next door",
    "Far side",
    "Village",
    "Town",
  ]);
});

it("keeps room for two places further out", () => {
  const near = [8, 7, 6, 5, 4, 3, 2, 1].map((km) => found(`Cafe ${km}`, km));
  const wide = [found("Best", 60), found("Second", 50), found("Third", 30)];
  expect(listed(near, wide)).toEqual([
    ...[1, 2, 3, 4, 5, 6].map((km) => `Cafe ${km}`),
    "Second",
    "Best",
  ]);
});

it("leaves out repeats and places too far for a map", () => {
  const near = [found("Station", 1), found("Station", 1.1), found("Pub", 1)];
  const wide = [found("Station", 1), found("Station", 5), found("Pub", 1400)];
  expect(listed(near, wide)).toEqual(["Station", "Pub", "Station"]);
});

it("names places, and addresses without a name", () => {
  const at = { lat: "53.38", lon: "-1.485" };
  const places = readPlaces(
    [
      {
        ...at,
        name: "Weston Park",
        display_name: "Weston Park, Sheffield, UK",
      },
      { ...at, name: "", display_name: "12, High Street, Sheffield, UK" },
    ],
    [],
    [],
    here,
  );
  expect(places.map(({ name }) => name)).toEqual([
    "Weston Park",
    "12 High Street",
  ]);
  expect(places[0].detail).toBe("1.0 km away, Sheffield, UK");
  expect(places[1].detail).toBe("1.0 km away, Sheffield, UK");
});

it("asks for a cycling route only for a bike ride", () => {
  const to = { lat: 53.4, lon: -1.5 };
  expect(routeUrl(here, to, "bike")).toContain("/routed-bike/");
  expect(routeUrl(here, to, "hike")).toContain("/routed-foot/");
  expect(routeUrl(here, to, "mountaineer")).toContain("/routed-foot/");
  expect(routeUrl(here, to, "run")).toContain(
    "/routed-foot/route/v1/foot/-1.470000,53.380000;-1.500000,53.400000?",
  );
});

it("reads the route, or says why there isn't one", () => {
  const answer = (...coordinates: [number, number][]) => ({
    code: "Ok",
    routes: [{ geometry: { coordinates } }],
  });
  expect(readRoute(answer([-1.47, 53.38], [-1.48, 53.39]))).toEqual([
    { lat: 53.38, lon: -1.47 },
    { lat: 53.39, lon: -1.48 },
  ]);
  expect(() => readRoute(answer([-1.47, 53.38], [-1.47, 53.38]))).toThrow(
    "already there",
  );
  expect(() => readRoute({ code: "NoRoute" })).toThrow("no way there");
});

it("mixes businesses in with the other places, nearest first", () => {
  const shop = (name: string, kmNorth: number) => ({
    name,
    area: "High Street, Sheffield",
    lat: here.lat + kmNorth / 111.195,
    lon: here.lon,
  });
  const places = readPlaces(
    [found("Boots", 1), found("Boots Lane", 3)],
    [],
    [shop("Boots", 1), shop("Boots Opticians", 2), shop("Boots", 150)],
    here,
  );
  expect(places.map(({ name }) => name)).toEqual([
    "Boots",
    "Boots Opticians",
    "Boots Lane",
  ]);
  expect(places[1].detail).toBe("2.0 km away, High Street, Sheffield");
});

it("lists a branch once when both searches know it", () => {
  const shop = (name: string, area: string) => ({
    name,
    area,
    lat: here.lat + 1 / 111.195,
    lon: here.lon,
  });
  const places = readPlaces(
    [found("Screwfix", 1)],
    [],
    [
      shop("SCREWFIX", ""),
      shop("Screwfix Sheffield - Mill Road", "Mill Road, Sheffield"),
      shop("Screwfix Cafe", "Mill Road, Sheffield"),
    ],
    here,
  );
  expect(places.map(({ name }) => name)).toEqual(["Screwfix", "Screwfix Cafe"]);
});

import { expect, it } from "vitest";
import { readPlaces, readRoute, routeUrl, searchUrl } from "../lib/journey.js";

const here = { lat: 53.38, lon: -1.47 };

it("searches near you first", () => {
  const url = new URL(searchUrl("St Mary's & All", here));
  expect(url.searchParams.get("q")).toBe("St Mary's & All");
  expect(url.searchParams.get("viewbox")).toBe("-1.97,53.88,-0.97,52.88");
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

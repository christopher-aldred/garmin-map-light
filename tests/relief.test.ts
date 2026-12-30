import { describe, expect, it } from "vitest";
import { makeRelief, MAX_RELIEF_POINTS } from "../lib/relief.js";
import {
  countLayerPoints,
  layerBytes,
  type OsmElement,
} from "../lib/route-pack.js";
import { MAX_STORED_BYTES } from "../lib/stored-route.js";
import { hill, north, terrain } from "./terrain.js";

const cliff = (id: number, metres: number[]): OsmElement[] => [
  ...metres.map((at, i) => ({ type: "node", id: id * 10 + i, ...north(at) })),
  {
    type: "way",
    id,
    nodes: metres.map((_, i) => id * 10 + i),
    tags: { natural: "cliff" },
  },
];

describe("relief", () => {
  it("draws a contour every 10 m, every fifth one a main contour", async () => {
    const route = [north(20), north(1020)];
    const { contours, mainContours } = await makeRelief(
      route,
      [],
      terrain(hill),
    );
    const heightsOf = (lines: number[][]) =>
      new Set(
        lines.map(([, south, , top]) => {
          expect(top - south).toBeLessThanOrEqual(12);
          return Math.round((20 + (south + top) / 2) / 100) * 10 + 200;
        }),
      );
    const main = [...heightsOf(mainContours)].sort();
    expect(main).toEqual([200, 250, 300]);
    const other = [...heightsOf(contours)].sort();
    expect(other).toEqual([
      180, 190, 210, 220, 230, 240, 260, 270, 280, 290, 310, 320,
    ]);
  });

  it("keeps cliffs near the route in their mapped direction", async () => {
    const elements = [...cliff(1, [100, 50]), ...cliff(2, [900, 950])];
    const route = [north(0), north(200)];
    const { cliffs } = await makeRelief(route, elements, terrain(hill));
    expect(cliffs).toEqual([[0, 50, 0, 100, 0, 100, 0, 50]]);
  });

  it("thins the contours of a long steep route to fit the watch", async () => {
    const steep = (lat: number) => 1500 + 300 * Math.sin((lat - 53) * 300);
    const route = [north(0), north(12_000)];
    const relief = await makeRelief(route, [], terrain(steep));
    const all = [...relief.contours, ...relief.mainContours];
    expect(all.length).toBeGreaterThan(0);
    expect(countLayerPoints(all)).toBeLessThanOrEqual(MAX_RELIEF_POINTS);
    expect(layerBytes(all)).toBeLessThanOrEqual(MAX_STORED_BYTES);
  });
});

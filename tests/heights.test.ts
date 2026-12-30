import { describe, expect, it } from "vitest";
import { metresClimbed, routeHeights, type LoadTile } from "../lib/heights.js";
import { hill, north, terrain } from "./terrain.js";

describe("route heights", () => {
  it("follows a steady climb in tenths of a metre", async () => {
    const heights = await routeHeights([north(0), north(1000)], terrain(hill));
    expect(heights).toHaveLength(41);
    for (const [bar, height] of heights.entries())
      expect(Math.abs(height - (2000 + bar * 25))).toBeLessThan(2);
  });

  it("ignores a single bad pixel", async () => {
    const spiky = terrain((_, pixel) => (pixel % 4099 === 0 ? 5000 : 300));
    const heights = await routeHeights([north(0), north(3000)], spiky);
    expect(new Set(heights)).toEqual(new Set([3000]));
  });

  it("keeps a long route to 121 heights and 12 tiles", async () => {
    const loaded: string[] = [];
    const flat = terrain(() => 50);
    const heights = await routeHeights([north(0), north(60_000)], (...tile) => {
      loaded.push(tile.join());
      return flat(...tile);
    });
    expect(heights).toHaveLength(121);
    expect(loaded.length).toBeLessThanOrEqual(12);
  });

  it("adds up only the climbing", () => {
    expect(metresClimbed([1000, 1200, 1100, 1250])).toBe(35);
    expect(metresClimbed([])).toBe(0);
  });
});

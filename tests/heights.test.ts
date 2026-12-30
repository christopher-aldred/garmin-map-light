import { describe, expect, it } from "vitest";
import { metresClimbed, routeHeights, type LoadTile } from "../lib/heights.js";

const METRES_PER_DEGREE = 111195;
const north = (metres: number) => ({
  lat: 53 + metres / METRES_PER_DEGREE,
  lon: -1.6,
});

function terrain(heightAt: (lat: number, pixel: number) => number): LoadTile {
  return async (zoom, _x, y) => {
    const data = new Uint8ClampedArray(256 * 256 * 4);
    for (let pixel = 0; pixel < 256 * 256; pixel++) {
      const row = y * 256 + Math.floor(pixel / 256) + 0.5;
      const angle = Math.PI * (1 - (2 * row) / (256 * 2 ** zoom));
      const lat = (Math.atan(Math.sinh(angle)) * 180) / Math.PI;
      const value = Math.round((heightAt(lat, pixel) + 32768) * 256);
      data.set([value >> 16, (value >> 8) & 255, value & 255, 255], pixel * 4);
    }
    return data;
  };
}

const hill = (lat: number) => 200 + (lat - 53) * METRES_PER_DEGREE * 0.1;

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

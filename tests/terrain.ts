import type { LoadTile } from "../lib/heights.js";

const METRES_PER_DEGREE = 111195;
export const north = (metres: number) => ({
  lat: 53 + metres / METRES_PER_DEGREE,
  lon: -1.6,
});

export function terrain(
  heightAt: (lat: number, pixel: number) => number,
): LoadTile {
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

export const hill = (lat: number) => 200 + (lat - 53) * METRES_PER_DEGREE * 0.1;

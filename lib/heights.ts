import { projection, type LatLon, type Point } from "./route-pack.js";
import { sampleLine } from "./snap.js";

export type LoadTile = (
  zoom: number,
  x: number,
  y: number,
) => Promise<Uint8ClampedArray>;

const TILE_PIXELS = 256;
const FINEST_ZOOM = 13;
const MAX_TILES = 12;
const SAMPLE_METRES = 10;
const MAX_SAMPLES = 3000;
const SPIKE_REACH = 2;
const SMOOTH_REACH = 3;
const BAR_METRES = 25;
const MAX_BARS = 120;

function toPixel({ lat, lon }: LatLon, zoom: number): Point {
  const size = TILE_PIXELS * 2 ** zoom;
  const angle = (lat * Math.PI) / 180;
  return [
    ((lon + 180) / 360) * size - 0.5,
    ((1 - Math.asinh(Math.tan(angle)) / Math.PI) / 2) * size - 0.5,
  ];
}

const corners = ([x, y]: Point): Point[] => {
  const [left, top] = [Math.floor(x), Math.floor(y)];
  return [
    [left, top],
    [left + 1, top],
    [left, top + 1],
    [left + 1, top + 1],
  ];
};

const tileOf = ([x, y]: Point) =>
  `${Math.floor(x / TILE_PIXELS)},${Math.floor(y / TILE_PIXELS)}`;

function chooseZoom(points: LatLon[], mostTiles: number) {
  for (let zoom = FINEST_ZOOM; ; zoom--) {
    const pixels = points.map((point) => toPixel(point, zoom));
    const tiles = new Set(pixels.flatMap(corners).map(tileOf));
    if (tiles.size <= mostTiles || zoom === 0) return { zoom, pixels, tiles };
  }
}

export async function readHeights(
  points: LatLon[],
  loadTile: LoadTile,
  mostTiles = MAX_TILES,
) {
  const { zoom, pixels, tiles } = chooseZoom(points, mostTiles);
  const loaded = new Map(
    await Promise.all(
      [...tiles].map(async (tile) => {
        const [x, y] = tile.split(",").map(Number);
        return [tile, await loadTile(zoom, x, y)] as const;
      }),
    ),
  );
  const heightAt = (corner: Point) => {
    const [column, row] = corner.map((value) => value % TILE_PIXELS);
    const start = (row * TILE_PIXELS + column) * 4;
    const [red, green, blue] =
      loaded.get(tileOf(corner))?.subarray(start) ?? [];
    return red * 256 + green + blue / 256 - 32768;
  };
  return pixels.map((pixel) => {
    const [x, y] = pixel.map((value) => value - Math.floor(value));
    const [nw, ne, sw, se] = corners(pixel).map(heightAt);
    return (1 - y) * (nw + x * (ne - nw)) + y * (sw + x * (se - sw));
  });
}

const around = (values: number[], middle: number, most: number) => {
  const reach = Math.min(most, middle, values.length - 1 - middle);
  return values.slice(middle - reach, middle + reach + 1);
};

const median = (values: number[]) =>
  [...values].sort((a, b) => a - b)[Math.floor(values.length / 2)];

const mean = (values: number[]) =>
  values.reduce((sum, value) => sum + value, 0) / values.length;

export async function routeHeights(
  points: LatLon[],
  loadTile: LoadTile,
): Promise<number[]> {
  const { toMetres, toDegrees } = projection(points[0]);
  const line = points.map(toMetres);
  const metres = line
    .slice(1)
    .reduce(
      (sum, [x, y], i) => sum + Math.hypot(x - line[i][0], y - line[i][1]),
      0,
    );
  if (!metres) return [];
  const steps = Math.min(MAX_SAMPLES, Math.ceil(metres / SAMPLE_METRES));
  const samples = sampleLine(line, metres / steps)
    .slice(0, steps + 1)
    .map(toDegrees);
  const raw = await readHeights(samples, loadTile);
  const steady = raw.map((_, i) => median(around(raw, i, SPIKE_REACH)));
  const smooth = steady.map((_, i) => mean(around(steady, i, SMOOTH_REACH)));
  const bars = Math.min(MAX_BARS, Math.max(1, Math.round(metres / BAR_METRES)));
  return Array.from({ length: bars + 1 }, (_, bar) => {
    const index = (bar / bars) * (smooth.length - 1);
    const before = smooth[Math.floor(index)];
    const after = smooth[Math.ceil(index)];
    return Math.round((before + (index % 1) * (after - before)) * 10);
  });
}

export const metresClimbed = (heights: number[]) =>
  Math.round(
    heights
      .slice(1)
      .reduce((sum, height, i) => sum + Math.max(0, height - heights[i]), 0) /
      10,
  );

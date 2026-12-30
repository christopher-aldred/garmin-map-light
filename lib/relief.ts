import { readHeights, type LoadTile } from "./heights.js";
import {
  chunkLine,
  countLayerPoints,
  joinWays,
  layerBytes,
  MARGIN,
  offRoute,
  projection,
  simplify,
  type LatLon,
  type OsmElement,
  type Point,
} from "./route-pack.js";
import { sampleLine } from "./snap.js";
import { MAX_STORED_BYTES } from "./stored-route.js";

export type Relief = {
  contours: number[][];
  mainContours: number[][];
  cliffs: number[][];
};

export const MAX_RELIEF_POINTS = 2000;
const MAX_CLIFF_POINTS = 600;
const MAX_TILES = 40;
const GRID = 20;
const CLIFF_TOLERANCE = 3;
const LINES_PER_MAIN = 5;
const SHORTEST_CONTOUR = 4;
const DETAIL_STEPS = [
  { step: 10, tolerance: 6 },
  { step: 10, tolerance: 9 },
  { step: 20, tolerance: 9 },
  { step: 50, tolerance: 12 },
  { step: 100, tolerance: 15 },
];

type Cell = [number, number];
type Grid = Map<number, number>;

const COLUMNS = 2 ** 20;
const keyOf = (column: number, row: number) =>
  (column + COLUMNS / 2) * COLUMNS + row + COLUMNS / 2;
const cellOf = (key: number): Cell => [
  Math.floor(key / COLUMNS) - COLUMNS / 2,
  (key % COLUMNS) - COLUMNS / 2,
];

function gridAround(route: Point[]): number[] {
  const reach = Math.ceil(MARGIN / GRID);
  const keys = new Set<number>();
  for (const [x, y] of sampleLine(route, GRID * 2)) {
    const [column, row] = [Math.round(x / GRID), Math.round(y / GRID)];
    for (let i = -reach; i <= reach; i++)
      for (let j = -reach; j <= reach; j++)
        if (Math.hypot(i, j) <= reach) keys.add(keyOf(column + i, row + j));
  }
  return [...keys];
}

function smooth(grid: Grid): Grid {
  const smoothed: Grid = new Map();
  for (const key of grid.keys()) {
    const [column, row] = cellOf(key);
    let sum = 0;
    let weights = 0;
    for (let i = -1; i <= 1; i++)
      for (let j = -1; j <= 1; j++) {
        const height = grid.get(keyOf(column + i, row + j));
        if (height === undefined) continue;
        const weight = (2 - Math.abs(i)) * (2 - Math.abs(j));
        sum += weight * height;
        weights += weight;
      }
    smoothed.set(key, sum / weights);
  }
  return smoothed;
}

function crossings(grid: Grid, [column, row]: Cell) {
  const corners: Cell[] = [
    [column, row],
    [column + 1, row],
    [column + 1, row + 1],
    [column, row + 1],
  ];
  const heights = corners.flatMap((corner) => grid.get(keyOf(...corner)) ?? []);
  if (heights.length < corners.length) return null;
  const edges = [
    keyOf(column, row) * 2,
    keyOf(column + 1, row) * 2 + 1,
    keyOf(column, row + 1) * 2,
    keyOf(column, row) * 2 + 1,
  ];
  const at = (level: number) =>
    edges.flatMap((edge, i) => {
      const next = (i + 1) % corners.length;
      const [from, to] = [heights[i], heights[next]];
      if (from < level === to < level) return [];
      const share = (level - from) / (to - from);
      const [[ax, ay], [bx, by]] = [corners[i], corners[next]];
      const point: Point = [
        (ax + share * (bx - ax)) * GRID,
        (ay + share * (by - ay)) * GRID,
      ];
      return [{ edge, point }];
    });
  return { lowest: Math.min(...heights), highest: Math.max(...heights), at };
}

function traceContours(grid: Grid, step: number): Map<number, Point[][]> {
  const points = new Map<number, Map<number, Point>>();
  const pieces = new Map<number, number[][]>();
  for (const key of grid.keys()) {
    const cell = crossings(grid, cellOf(key));
    if (!cell) continue;
    const first = Math.ceil(cell.lowest / step) * step;
    for (let level = first; level <= cell.highest; level += step) {
      const found = cell.at(level);
      const placed = points.get(level) ?? new Map<number, Point>();
      for (const { edge, point } of found) placed.set(edge, point);
      points.set(level, placed);
      const joined = pieces.get(level) ?? [];
      for (let i = 0; i + 1 < found.length; i += 2)
        joined.push([found[i].edge, found[i + 1].edge]);
      pieces.set(level, joined);
    }
  }
  const lines = new Map<number, Point[][]>();
  for (const [level, joined] of pieces)
    lines.set(
      level,
      joinWays(joined)
        .filter((edges) => edges.length >= SHORTEST_CONTOUR)
        .map((edges) =>
          edges.flatMap((edge) => {
            const point = points.get(level)?.get(edge);
            return point ? [point] : [];
          }),
        ),
    );
  return lines;
}

function findCliffs(
  elements: OsmElement[],
  toMetres: (point: LatLon) => Point,
  route: Point[],
): number[][] {
  const nodes = new Map<number, Point>();
  for (const { type, id, lat, lon } of elements)
    if (type === "node" && lat !== undefined && lon !== undefined)
      nodes.set(id, toMetres({ lat, lon }));
  const near = elements
    .filter(({ type, tags }) => type === "way" && tags?.natural === "cliff")
    .flatMap(({ nodes: ids = [] }) =>
      chunkLine(
        ids.flatMap((id) => {
          const point = nodes.get(id);
          return point ? [point] : [];
        }),
        CLIFF_TOLERANCE,
      ),
    )
    .map((line) => ({ line, off: offRoute(line, route) }))
    .filter(({ off }) => off <= MARGIN)
    .sort((a, b) => a.off - b.off);
  let points = 0;
  return near.flatMap(({ line }) => {
    points += countLayerPoints([line]);
    return points <= MAX_CLIFF_POINTS ? [line] : [];
  });
}

export async function makeRelief(
  points: LatLon[],
  elements: OsmElement[],
  loadTile: LoadTile,
): Promise<Relief> {
  const { toMetres, toDegrees } = projection(points[0]);
  const route = simplify(points.map(toMetres), 10);
  const cliffs = findCliffs(elements, toMetres, route);

  const keys = gridAround(route);
  const places = keys.map((key) => {
    const [column, row] = cellOf(key);
    return toDegrees([column * GRID, row * GRID]);
  });
  const heights = await readHeights(places, loadTile, MAX_TILES);
  const grid = smooth(new Map(keys.map((key, i) => [key, heights[i]])));

  for (const { step, tolerance } of DETAIL_STEPS) {
    const relief: Relief = { contours: [], mainContours: [], cliffs };
    for (const [level, lines] of traceContours(grid, step)) {
      const isMain = level % (step * LINES_PER_MAIN) === 0;
      const layer = isMain ? relief.mainContours : relief.contours;
      layer.push(...lines.flatMap((line) => chunkLine(line, tolerance)));
    }
    const all = Object.values(relief).flat();
    const isSmall = layerBytes(all) <= MAX_STORED_BYTES;
    if (isSmall && countLayerPoints(all) <= MAX_RELIEF_POINTS) return relief;
  }
  return { contours: [], mainContours: [], cliffs };
}

import type { Relief } from "./relief.js";
import { MAX_STORED_BYTES } from "./stored-route.js";

export type LatLon = { lat: number; lon: number };
export type Point = [number, number];
type Bounds = { minX: number; minY: number; maxX: number; maxY: number };

export type OsmElement = {
  type: string;
  id: number;
  lat?: number;
  lon?: number;
  nodes?: number[];
  tags?: Record<string, string>;
  members?: { type: string; ref: number; role: string }[];
};

export type RoutePack = {
  name: string;
  origin: [number, number];
  route: number[];
  turns: number[];
  heights: number[];
  roads: number[][];
  paths: number[][];
  streams: number[][];
  water: number[][];
  woods: number[][];
  far?: Layers;
  relief?: Relief;
};

export const LAYERS = ["roads", "paths", "streams", "water", "woods"] as const;
type LayerName = (typeof LAYERS)[number];
export type Layers = Record<LayerName, number[][]>;
type Piece = { layer: LayerName; farRank: number; chunks: number[][] };

const METRES_PER_DEGREE = 111195;
export const MARGIN = 300;
export const FAR_MARGIN = 700;
export const MAX_FAR_POINTS = 1500;
const FAR_TOLERANCE = 10;
const NEVER_FAR = Infinity;
export const MAX_POINTS = 1800;
export const MAX_POLYGON_POINTS = 60;
const DETAIL_STEPS: [number, number][] = [
  [2, MARGIN],
  [4, MARGIN],
  [7, MARGIN],
  [10, 150],
  [15, 60],
];
const LINE_CHUNK = 24;
const MAX_ROUTE_POINTS = 1000;
const TURN_DEGREES = 35;
const JUNCTION_REACH = 15;
const CORNER_DEGREES = 45;
const CORNER_REACH = 25;
const LASTING_DEGREES = 30;
const TURN_SPACING = 20;
const BOUNDS_LENGTH = 4;

export const PATHS = new Set(
  "path footway bridleway steps cycleway track pedestrian".split(" "),
);
export const ROADS = new Set(
  "motorway trunk primary secondary tertiary unclassified residential living_street service road motorway_link trunk_link primary_link secondary_link tertiary_link".split(
    " ",
  ),
);
const SIDE_STREETS = new Set(["residential", "living_street", "road"]);
const RIVERS = new Set(["river", "canal"]);
const PAVEMENTS = new Set(["sidewalk", "crossing", "traffic_island"]);
const SHORT_WAYS = new Set([
  "link",
  "driveway",
  "parking_aisle",
  "drive-through",
]);
const SAME_LINE = 1;
const SMALLEST_CELL = 20;

export const isPavement = (tags: Record<string, string>) =>
  PAVEMENTS.has(tags.footway);
const isClutter = (tags: Record<string, string>) =>
  isPavement(tags) ||
  SHORT_WAYS.has(tags.footway) ||
  SHORT_WAYS.has(tags.service);

export function readGpx(xml: string): LatLon[] {
  const read = (tag: string) =>
    [...xml.matchAll(new RegExp(`<${tag}\\s([^>]*)>`, "g"))].map(
      ([, attributes]) => ({
        lat: Number(/\blat=["']([^"']+)/.exec(attributes)?.[1]),
        lon: Number(/\blon=["']([^"']+)/.exec(attributes)?.[1]),
      }),
    );
  const track = read("trkpt");
  const points = track.length ? track : read("rtept");
  if (points.length < 2)
    throw new Error("The GPX file has no track or route with two points.");
  if (points.some(({ lat, lon }) => !isFinite(lat) || !isFinite(lon)))
    throw new Error("The GPX file has a point without a position.");
  return points;
}

export function routeName(xml: string): string | null {
  const name = /<(?:trk|rte|metadata)>\s*<name>([^<]*)<\/name>/.exec(xml)?.[1];
  return name?.trim() || null;
}

export function projection(origin: LatLon) {
  const lonScale = METRES_PER_DEGREE * Math.cos((origin.lat * Math.PI) / 180);
  return {
    toMetres: ({ lat, lon }: LatLon): Point => [
      (lon - origin.lon) * lonScale,
      (lat - origin.lat) * METRES_PER_DEGREE,
    ],
    toDegrees: ([x, y]: Point): LatLon => ({
      lat: origin.lat + y / METRES_PER_DEGREE,
      lon: origin.lon + x / lonScale,
    }),
  };
}

export const distance = (a: Point, b: Point) =>
  Math.hypot(a[0] - b[0], a[1] - b[1]);

export function lineLength(points: LatLon[]): number {
  if (!points.length) return 0;
  const line = points.map(projection(points[0]).toMetres);
  return line.reduce(
    (sum, point, i) => sum + (i ? distance(line[i - 1], point) : 0),
    0,
  );
}

function nearestOnSegment(point: Point, a: Point, b: Point): Point {
  const dx = b[0] - a[0];
  const dy = b[1] - a[1];
  const lengthSquared = dx * dx + dy * dy;
  if (!lengthSquared) return a;
  const t = ((point[0] - a[0]) * dx + (point[1] - a[1]) * dy) / lengthSquared;
  const clamped = Math.max(0, Math.min(1, t));
  return [a[0] + clamped * dx, a[1] + clamped * dy];
}

export function nearestOnLine(point: Point, line: Point[]) {
  let best = { off: Infinity, along: 0, at: line[0] };
  let along = 0;
  for (let i = 1; i < line.length; i++) {
    const nearest = nearestOnSegment(point, line[i - 1], line[i]);
    const off = distance(point, nearest);
    if (off < best.off)
      best = {
        off,
        along: along + distance(line[i - 1], nearest),
        at: nearest,
      };
    along += distance(line[i - 1], line[i]);
  }
  return best;
}

export function nearLine(line: Point[], reach: number) {
  const size = Math.max(reach, SMALLEST_CELL);
  const key = (x: number, y: number) => `${x},${y}`;
  const cells = new Set<string>();
  const add = ([x, y]: Point) => {
    for (let i = -1; i <= 1; i++)
      for (let j = -1; j <= 1; j++)
        cells.add(key(Math.floor(x / size) + i, Math.floor(y / size) + j));
  };
  line.forEach((point, i) => {
    const last = line[Math.max(0, i - 1)];
    const steps = Math.ceil(distance(last, point) / size);
    for (let step = 1; step < steps; step++)
      add([
        last[0] + (step / steps) * (point[0] - last[0]),
        last[1] + (step / steps) * (point[1] - last[1]),
      ]);
    add(point);
  });
  return (point: Point) => {
    const [x, y] = point;
    return (
      cells.has(key(Math.floor(x / size), Math.floor(y / size))) &&
      nearestOnLine(point, line).off <= reach
    );
  };
}

function pointAt(line: Point[], target: number): Point {
  let left = Math.max(0, target);
  for (let i = 1; i < line.length; i++) {
    const length = distance(line[i - 1], line[i]);
    if (left <= length && length > 0) {
      const t = left / length;
      const [ax, ay] = line[i - 1];
      return [ax + t * (line[i][0] - ax), ay + t * (line[i][1] - ay)];
    }
    left -= length;
  }
  return line[line.length - 1];
}

export function simplify(line: Point[], tolerance: number): Point[] {
  if (line.length < 3) return line;
  const first = line[0];
  const last = line[line.length - 1];
  let furthest = 0;
  let split = 0;
  for (let i = 1; i < line.length - 1; i++) {
    const off = distance(line[i], nearestOnSegment(line[i], first, last));
    if (off > furthest) {
      furthest = off;
      split = i;
    }
  }
  if (furthest <= tolerance) return [first, last];
  return [
    ...simplify(line.slice(0, split + 1), tolerance).slice(0, -1),
    ...simplify(line.slice(split), tolerance),
  ];
}

function routeBetween(from: number, to: number, route: Point[]): Point[] {
  let along = 0;
  const passed: Point[] = [];
  route.forEach((point, i) => {
    along += distance(route[Math.max(0, i - 1)], point);
    if (along > Math.min(from, to) && along < Math.max(from, to))
      passed.push(point);
  });
  return from > to ? passed.reverse() : passed;
}

function simplifyAlong(
  ids: number[],
  nodes: Map<number, Point>,
  followed: Set<number>,
  route: Point[],
  tolerance: number,
): Point[] {
  const line = placeNodes(ids, nodes);
  const simple: Point[] = [];
  let piece: Point[] = [];
  const finish = (limit: number) => {
    simple.push(...simplify(piece, limit).slice(0, -1));
    piece = piece.slice(-1);
  };
  line.forEach((point, i) => {
    if (!followed.has(ids[i])) {
      piece.push(point);
      return;
    }
    const { at, along } = nearestOnLine(point, route);
    if (!followed.has(ids[i - 1])) {
      piece.push(at);
      finish(tolerance);
    } else {
      const before = nearestOnLine(line[i - 1], route).along;
      const length = distance(line[i - 1], point);
      if (Math.abs(along - before) <= length + tolerance)
        piece.push(...routeBetween(before, along, route));
      piece.push(at);
    }
    if (!followed.has(ids[i + 1])) finish(SAME_LINE / 2);
  });
  return [...simple, ...simplify(piece, tolerance)];
}

function clipPolygon(polygon: Point[], bounds: Bounds): Point[] {
  const edges: [0 | 1, number, 1 | -1][] = [
    [0, bounds.minX, 1],
    [0, bounds.maxX, -1],
    [1, bounds.minY, 1],
    [1, bounds.maxY, -1],
  ];
  return edges.reduce<Point[]>((points, [axis, limit, sign]) => {
    const inside = (point: Point) => (point[axis] - limit) * sign >= 0;
    return points.flatMap((point, i) => {
      const previous = points[(i + points.length - 1) % points.length];
      if (inside(point) === inside(previous))
        return inside(point) ? [point] : [];
      const t = (limit - previous[axis]) / (point[axis] - previous[axis]);
      const crossing: Point = [
        previous[0] + t * (point[0] - previous[0]),
        previous[1] + t * (point[1] - previous[1]),
      ];
      return inside(point) ? [crossing, point] : [crossing];
    });
  }, polygon);
}

function clipLine(line: Point[], bounds: Bounds): Point[][] {
  const pieces: Point[][] = [];
  let piece: Point[] = [];
  for (let i = 1; i < line.length; i++) {
    const clipped = clipSegment(line[i - 1], line[i], bounds);
    if (!clipped) continue;
    const end = piece[piece.length - 1];
    if (!end || distance(end, clipped[0]) > 0.01) {
      piece = [clipped[0]];
      pieces.push(piece);
    }
    piece.push(clipped[1]);
  }
  return pieces;
}

function clipSegment(a: Point, b: Point, bounds: Bounds) {
  let enter = 0;
  let leave = 1;
  const delta: Point = [b[0] - a[0], b[1] - a[1]];
  const limits: [number, number][] = [
    [-delta[0], a[0] - bounds.minX],
    [delta[0], bounds.maxX - a[0]],
    [-delta[1], a[1] - bounds.minY],
    [delta[1], bounds.maxY - a[1]],
  ];
  for (const [direction, room] of limits) {
    if (direction === 0 && room < 0) return null;
    if (direction < 0) enter = Math.max(enter, room / direction);
    if (direction > 0) leave = Math.min(leave, room / direction);
  }
  if (enter >= leave) return null;
  const at = (t: number): Point => [a[0] + t * delta[0], a[1] + t * delta[1]];
  return [at(enter), at(leave)] as const;
}

function joinRings(lines: number[][]): number[][] {
  const open = lines.map((line) => [...line]);
  const rings: number[][] = [];
  while (open.length) {
    const ring = open.pop() ?? [];
    let extended = true;
    while (ring[0] !== ring[ring.length - 1] && extended) {
      const end = ring[ring.length - 1];
      const next = open.findIndex(
        (line) => line[0] === end || line[line.length - 1] === end,
      );
      extended = next >= 0;
      if (!extended) continue;
      const [line] = open.splice(next, 1);
      ring.push(...(line[0] === end ? line : line.reverse()).slice(1));
    }
    if (ring.length > 3 && ring[0] === ring[ring.length - 1]) rings.push(ring);
  }
  return rings;
}

export function joinWays(ways: number[][]): number[][] {
  const byEnd = new Map<number, number[][]>();
  for (const way of ways)
    for (const end of new Set([way[0], way[way.length - 1]]))
      byEnd.set(end, [...(byEnd.get(end) ?? []), way]);
  const used = new Set<number[]>();
  const extend = (line: number[]) => {
    for (;;) {
      const end = line[line.length - 1];
      const next = byEnd.get(end)?.find((way) => !used.has(way));
      if (!next) return line;
      used.add(next);
      const onward = next[0] === end ? next : [...next].reverse();
      line.push(...onward.slice(1));
    }
  };
  return ways.flatMap((way) => {
    if (used.has(way)) return [];
    used.add(way);
    return [extend(extend([...way]).reverse())];
  });
}

function withBounds(points: Point[]): number[] {
  const rounded = points.map(([x, y]) => [Math.round(x), Math.round(y)]);
  const xs = rounded.map(([x]) => x);
  const ys = rounded.map(([, y]) => y);
  return [
    Math.min(...xs),
    Math.min(...ys),
    Math.max(...xs),
    Math.max(...ys),
    ...rounded.flat(),
  ];
}

export const chunkLine = (line: Point[], tolerance: number) =>
  cutLine(simplify(line, tolerance));

function cutLine(simple: Point[]): number[][] {
  const chunks: number[][] = [];
  for (let i = 0; i < simple.length - 1; i += LINE_CHUNK - 1)
    chunks.push(withBounds(simple.slice(i, i + LINE_CHUNK)));
  return chunks;
}

function packPolygon(ring: Point[], bounds: Bounds, tolerance: number) {
  const clipped = clipPolygon(ring.slice(0, -1), bounds);
  if (clipped.length < 3) return [];
  let limit = tolerance;
  let simple = simplify(clipped, limit);
  while (simple.length > MAX_POLYGON_POINTS) {
    limit *= 1.5;
    simple = simplify(clipped, limit);
  }
  return simple.length < 3 ? [] : [withBounds(simple)];
}

const NUMBER_BYTES = 5;

export const layerBytes = (layer: number[][]) =>
  layer.reduce((sum, line) => sum + (line.length + 1) * NUMBER_BYTES, 0);

export const storedBytes = (pack: RoutePack) =>
  200 +
  layerBytes([
    pack.route,
    pack.turns,
    pack.heights,
    ...LAYERS.flatMap((layer) => pack[layer]),
  ]);

export const countLayerPoints = (layer: number[][]) =>
  layer.reduce((sum, line) => sum + (line.length - BOUNDS_LENGTH) / 2, 0);

export const countPoints = (pack: RoutePack) =>
  pack.route.length / 2 +
  countLayerPoints(LAYERS.flatMap((layer) => pack[layer]));

function simplifyRoute(line: Point[], tolerance: number): Point[] {
  const simple = simplify(line, tolerance);
  return simple.length <= MAX_ROUTE_POINTS
    ? simple
    : simplifyRoute(line, tolerance * 1.5);
}

const emptyLayers = (): Layers => ({
  roads: [],
  paths: [],
  streams: [],
  water: [],
  woods: [],
});

const fits = (pack: RoutePack) =>
  countPoints(pack) <= MAX_POINTS && storedBytes(pack) <= MAX_STORED_BYTES;

function keepNearest(pack: RoutePack, route: Point[]): RoutePack {
  const kept: RoutePack = { ...pack, ...emptyLayers() };
  let points = countPoints(kept);
  let bytes = storedBytes(kept);
  const pieces = LAYERS.flatMap((layer) =>
    pack[layer].map((line) => ({ layer, line, off: offRoute(line, route) })),
  ).sort((a, b) => a.off - b.off);
  for (const { layer, line } of pieces) {
    points += (line.length - BOUNDS_LENGTH) / 2;
    bytes += (line.length + 1) * NUMBER_BYTES;
    if (points > MAX_POINTS || bytes > MAX_STORED_BYTES) break;
    kept[layer].push(line);
  }
  return kept;
}

function gapToRoute(line: number[], route: Point[]): number {
  const points = pointsOf(line);
  return route.reduce(
    (gap, point) => Math.min(gap, nearestOnLine(point, points).off),
    offRoute(line, route),
  );
}

const pointsOf = (line: number[]): Point[] =>
  Array.from({ length: (line.length - BOUNDS_LENGTH) / 2 }, (_, i) => [
    line[BOUNDS_LENGTH + i * 2],
    line[BOUNDS_LENGTH + i * 2 + 1],
  ]);

function joinLeftOver(chunks: number[][], kept: Set<number[]>): Point[][] {
  const lines: Point[][] = [];
  let isJoined = false;
  for (const chunk of chunks) {
    const isLeft = !kept.has(chunk);
    if (isLeft && isJoined)
      lines[lines.length - 1].push(...pointsOf(chunk).slice(1));
    else if (isLeft) lines.push(pointsOf(chunk));
    isJoined = isLeft;
  }
  return lines;
}

function around({ minX, minY, maxX, maxY }: Bounds, outer: Bounds): Bounds[] {
  return [
    { ...outer, maxY: minY },
    { ...outer, minY: maxY },
    { minX: outer.minX, minY, maxX: minX, maxY },
    { minX: maxX, minY, maxX: outer.maxX, maxY },
  ];
}

function pickFar(
  pieces: Piece[],
  polygons: { layer: LayerName; line: number[] }[],
  pack: RoutePack,
  route: Point[],
): Layers {
  const kept = new Set(LAYERS.flatMap((layer) => pack[layer]));
  const lines = pieces
    .filter(({ farRank }) => farRank < NEVER_FAR)
    .flatMap(({ layer, farRank, chunks }) =>
      joinLeftOver(chunks, kept)
        .flatMap((line) => chunkLine(line, FAR_TOLERANCE))
        .map((line) => ({
          layer,
          line,
          farRank,
          off: gapToRoute(line, route),
        })),
    )
    .filter(({ off }) => off <= FAR_MARGIN);
  const areas = polygons.map((polygon) => ({
    ...polygon,
    farRank: 0,
    off: gapToRoute(polygon.line, route),
  }));
  const far = emptyLayers();
  let points = 0;
  let bytes = 0;
  for (const { layer, line } of [...areas, ...lines].sort(
    (a, b) => a.farRank - b.farRank || a.off - b.off,
  )) {
    points += countLayerPoints([line]);
    bytes += layerBytes([line]);
    if (points > MAX_FAR_POINTS || bytes > MAX_STORED_BYTES) break;
    far[layer].push(line);
  }
  return far;
}

export function offRoute(line: number[], route: Point[]): number {
  let off = Infinity;
  for (let i = BOUNDS_LENGTH; i < line.length; i += 2)
    off = Math.min(off, nearestOnLine([line[i], line[i + 1]], route).off);
  return off;
}

function boundsOf(line: Point[]): Bounds {
  const box = {
    minX: Infinity,
    minY: Infinity,
    maxX: -Infinity,
    maxY: -Infinity,
  };
  for (const [x, y] of line) {
    box.minX = Math.min(box.minX, x);
    box.minY = Math.min(box.minY, y);
    box.maxX = Math.max(box.maxX, x);
    box.maxY = Math.max(box.maxY, y);
  }
  return box;
}

const offBounds = ([x, y]: Point, { minX, minY, maxX, maxY }: Bounds) =>
  Math.hypot(Math.max(minX - x, 0, x - maxX), Math.max(minY - y, 0, y - maxY));

type Way = { nodes: number[]; line: Point[]; tags: Record<string, string> };

function findTurns(route: Point[], ways: Way[]): number[] {
  const walkable = ways.filter(
    ({ tags }) => PATHS.has(tags.highway) || ROADS.has(tags.highway),
  );
  const branches = new Map<number, { at: Point; count: number }>();
  for (const { nodes, line } of walkable)
    nodes.forEach((node, i) => {
      const seen = branches.get(node) ?? { at: line[i], count: 0 };
      seen.count += i > 0 && i < nodes.length - 1 ? 2 : 1;
      branches.set(node, seen);
    });

  const isNear = nearLine(route, JUNCTION_REACH);
  const junctions = [...branches.values()]
    .filter(({ at, count }) => count >= 3 && isNear(at))
    .map(({ at }) => nearestOnLine(at, route))
    .map(({ along }) => ({ along, bend: bendAt(route, along, JUNCTION_REACH) }))
    .filter(({ bend }) => Math.abs(bend) >= TURN_DEGREES);

  let length = 0;
  const corners = route.flatMap((point, i) => {
    length += i ? distance(route[i - 1], point) : 0;
    const bend = bendAt(route, length, JUNCTION_REACH);
    const lasting = bendAt(route, length, CORNER_REACH) * Math.sign(bend);
    const isCorner =
      Math.abs(bend) >= CORNER_DEGREES && lasting >= LASTING_DEGREES;
    return isCorner ? [{ along: length, bend }] : [];
  });

  const candidates = [...junctions, ...corners]
    .filter(
      ({ along }) => along > JUNCTION_REACH && along < length - JUNCTION_REACH,
    )
    .sort((a, b) => a.along - b.along);

  const turns: typeof candidates = [];
  for (const turn of candidates) {
    const last = turns[turns.length - 1];
    if (!last || turn.along - last.along > TURN_SPACING) turns.push(turn);
    else if (Math.abs(turn.bend) > Math.abs(last.bend))
      turns[turns.length - 1] = turn;
  }
  const boxed = walkable.map((way) => ({ way, box: boundsOf(way.line) }));
  return turns.flatMap(({ along, bend }) => {
    const after = pointAt(route, along + TURN_SPACING);
    const onto = boxed.reduce<{ off: number; way?: Way }>(
      (best, { way, box }) => {
        if (offBounds(after, box) >= best.off) return best;
        const { off } = nearestOnLine(after, way.line);
        return off < best.off ? { off, way } : best;
      },
      { off: Infinity },
    );
    const ontoRoad = !!onto.way && ROADS.has(onto.way.tags.highway);
    return [Math.round(along), bend > 0 ? 1 : -1, ontoRoad ? 1 : 0];
  });
}

function bendAt(route: Point[], along: number, reach: number): number {
  const before = pointAt(route, along - reach);
  const at = pointAt(route, along);
  const after = pointAt(route, along + reach);
  const bearing = (a: Point, b: Point) =>
    (Math.atan2(b[0] - a[0], b[1] - a[1]) * 180) / Math.PI;
  return ((bearing(at, after) - bearing(before, at) + 540) % 360) - 180;
}

export function nodePoints(
  elements: OsmElement[],
  toMetres: (point: LatLon) => Point,
): Map<number, Point> {
  const nodes = new Map<number, Point>();
  for (const { type, id, lat, lon } of elements)
    if (type === "node" && lat !== undefined && lon !== undefined)
      nodes.set(id, toMetres({ lat, lon }));
  return nodes;
}

export const placeNodes = (ids: number[], nodes: Map<number, Point>) =>
  ids.flatMap((id) => {
    const point = nodes.get(id);
    return point ? [point] : [];
  });

export function makeRoutePack(
  name: string,
  gpx: LatLon[],
  elements: OsmElement[],
  heights: number[] = [],
): RoutePack {
  const origin = gpx[0];
  const { toMetres } = projection(origin);
  const fullRoute = gpx.map(toMetres);
  const xs = fullRoute.map(([x]) => x);
  const ys = fullRoute.map(([, y]) => y);
  const boundsWithin = (margin: number): Bounds => ({
    minX: Math.min(...xs) - margin,
    minY: Math.min(...ys) - margin,
    maxX: Math.max(...xs) + margin,
    maxY: Math.max(...ys) + margin,
  });
  const bounds = boundsWithin(MARGIN);
  const farBounds = boundsWithin(FAR_MARGIN);

  const outline = simplify(fullRoute, 10);

  const nodes = nodePoints(elements, toMetres);
  const toLine = (ids: number[]) => placeNodes(ids, nodes);
  const wayNodes = new Map<number, number[]>();
  for (const { type, id, nodes: ids } of elements)
    if (type === "way" && ids)
      wayNodes.set(
        id,
        ids.filter((node) => nodes.has(node)),
      );
  const ways = elements.flatMap(({ type, id, tags }) => {
    const ids = wayNodes.get(id);
    if (type !== "way" || !tags || !ids || ids.length < 2) return [];
    return [{ nodes: ids, line: toLine(ids), tags }];
  });
  const areas = elements.flatMap(({ type, tags, members }) => {
    if (type !== "relation" || !tags || !members) return [];
    const outer = members
      .filter((member) => member.type === "way" && member.role !== "inner")
      .flatMap(({ ref }) => {
        const ids = wayNodes.get(ref);
        return ids && ids.length > 1 ? [ids] : [];
      });
    return joinRings(outer).map((ring) => ({ line: toLine(ring), tags }));
  });
  const closed = [
    ...ways.filter(({ nodes: ids }) => ids[0] === ids[ids.length - 1]),
    ...areas,
  ];
  const isWater = (tags: Record<string, string>) => tags.natural === "water";
  const isWood = (tags: Record<string, string>) =>
    tags.natural === "wood" || tags.landuse === "forest";

  const isNear = nearLine(fullRoute, SAME_LINE);
  const followed = new Set<number>();
  for (const { nodes: ids, line, tags } of ways)
    if (ROADS.has(tags.highway) || PATHS.has(tags.highway))
      ids.forEach((id, i) => {
        if (isNear(line[i])) followed.add(id);
      });
  const isHidden = ({ nodes: ids, tags }: (typeof ways)[number]) =>
    isClutter(tags) &&
    !ids.some((id, i) => followed.has(id) && followed.has(ids[i + 1]));
  const shown = ways.filter((way) => !isHidden(way));

  const piecesAt = (route: Point[], tolerance: number): Piece[] => {
    const pieces = (
      layer: LayerName,
      farRank: number,
      wanted: (tags: Record<string, string>) => boolean,
    ) =>
      joinWays(
        shown.filter(({ tags }) => wanted(tags)).map(({ nodes: ids }) => ids),
      )
        .map((ids) => simplifyAlong(ids, nodes, followed, route, tolerance))
        .flatMap((line) => clipLine(line, farBounds))
        .map((line) => ({ layer, farRank, chunks: cutLine(line) }));
    const isSideStreet = ({ highway }: Record<string, string>) =>
      SIDE_STREETS.has(highway);
    const isService = ({ highway }: Record<string, string>) =>
      highway === "service";
    const isThroughRoad = (tags: Record<string, string>) =>
      ROADS.has(tags.highway) && !isSideStreet(tags) && !isService(tags);
    return [
      ...pieces("roads", 0, isThroughRoad),
      ...pieces("roads", 1, isSideStreet),
      ...pieces("roads", NEVER_FAR, isService),
      ...pieces("paths", 2, (tags) => PATHS.has(tags.highway)),
      ...pieces("streams", 0, (tags) => RIVERS.has(tags.waterway)),
      ...pieces("streams", 2, (tags) => tags.waterway === "stream"),
    ];
  };

  const polygonsIn = (areaBounds: Bounds, tolerance: number) => {
    const polygons = (
      layer: LayerName,
      wanted: (tags: Record<string, string>) => boolean,
    ) =>
      closed
        .filter(({ tags }) => wanted(tags))
        .flatMap(({ line }) => packPolygon(line, areaBounds, tolerance))
        .map((line) => ({ layer, line }));
    return [...polygons("water", isWater), ...polygons("woods", isWood)];
  };

  const packAt = (tolerance: number, reach: number) => {
    const route = simplifyRoute(fullRoute, Math.min(tolerance, 4)).map(
      ([x, y]): Point => [Math.round(x), Math.round(y)],
    );
    const pieces = piecesAt(route, tolerance);
    const layers = emptyLayers();
    for (const { layer, chunks } of pieces)
      layers[layer].push(
        ...chunks.filter((line) => offRoute(line, outline) <= reach),
      );
    for (const { layer, line } of polygonsIn(bounds, tolerance * 2))
      layers[layer].push(line);
    const pack: RoutePack = {
      name,
      origin: [Math.round(origin.lat * 1e6), Math.round(origin.lon * 1e6)],
      route: route.flat(),
      turns: findTurns(route, ways),
      heights,
      ...layers,
    };
    return { pack, pieces };
  };

  let { pack, pieces } = packAt(...DETAIL_STEPS[0]);
  for (const step of DETAIL_STEPS.slice(1))
    if (!fits(pack)) ({ pack, pieces } = packAt(...step));
  if (!fits(pack)) pack = keepNearest(pack, outline);
  if (!fits(pack))
    throw new Error(
      "This route is too long for the watch. Split it into shorter ones.",
    );
  const farAreas = around(bounds, farBounds).flatMap((strip) =>
    polygonsIn(strip, FAR_TOLERANCE),
  );
  return { ...pack, far: pickFar(pieces, farAreas, pack, outline) };
}

import {
  distance,
  isPavement,
  nearLine,
  PATHS,
  projection,
  ROADS,
  type LatLon,
  type OsmElement,
  type Point,
} from "./route-pack.js";

type Link = { to: number; metres: number };
type Network = {
  at: Point[];
  ways: number[];
  links: Link[][];
};
type Candidate = { at: Point; node: number | null; cost: number };
type Trace = { metres: number; nodes: number[] };

const ROAD_WIDTH = 8;
const FINGER_PIXELS = 10;
const MIN_SLACK = 6;
const MAX_SLACK = 120;
const NODE_SPACING = 12;
const REACH = 3;
const MAX_CANDIDATES = 6;
const NO_PATH_COST = 20;
const DETOUR = 3;
const EXTRA_REACH = 200;
const NO_WALKING = new Set(["motorway", "motorway_link"]);
const ALLOWED = new Set(["yes", "designated", "permissive"]);

function isWalkable(tags: Record<string, string>) {
  if (!PATHS.has(tags.highway) && !ROADS.has(tags.highway)) return false;
  if (isPavement(tags)) return false;
  if (NO_WALKING.has(tags.highway) || tags.foot === "no") return false;
  const isClosed = tags.access === "no" || tags.access === "private";
  return !isClosed || ALLOWED.has(tags.foot);
}

function buildNetwork(
  elements: OsmElement[],
  toMetres: (point: LatLon) => Point,
  isAllowed: (point: Point) => boolean,
): Network {
  const places = new Map<number, Point>();
  for (const { type, id, lat, lon } of elements)
    if (type === "node" && lat !== undefined && lon !== undefined)
      places.set(id, toMetres({ lat, lon }));
  const network: Network = { at: [], ways: [], links: [] };
  const indexes = new Map<number, number>();
  const add = (at: Point, way: number) => {
    network.links.push([]);
    network.ways.push(way);
    return network.at.push(at) - 1;
  };
  const link = (from: number, to: number) => {
    if (![from, to].every((node) => isAllowed(network.at[node]))) return;
    const metres = distance(network.at[from], network.at[to]);
    network.links[from].push({ to, metres });
    network.links[to].push({ to: from, metres });
  };
  for (const { type, id, nodes, tags } of elements) {
    if (type !== "way" || !nodes || !tags || !isWalkable(tags)) continue;
    let last: number | null = null;
    for (const node of nodes) {
      const place = places.get(node);
      if (!place) {
        last = null;
        continue;
      }
      const index = indexes.get(node) ?? add(place, id);
      indexes.set(node, index);
      if (last !== null) {
        const from = network.at[last];
        const steps = Math.ceil(distance(from, place) / NODE_SPACING);
        for (let step = 1; step < steps; step++) {
          const t = step / steps;
          const between: number = add(
            [
              from[0] + t * (place[0] - from[0]),
              from[1] + t * (place[1] - from[1]),
            ],
            id,
          );
          link(last, between);
          last = between;
        }
        link(last, index);
      }
      last = index;
    }
  }
  return network;
}

export function sampleLine(line: Point[], spacing: number): Point[] {
  const samples = [line[0]];
  let left = spacing;
  for (let i = 1; i < line.length; i++) {
    let from = line[i - 1];
    let length = distance(from, line[i]);
    while (length >= left) {
      const t = left / length;
      from = [
        from[0] + t * (line[i][0] - from[0]),
        from[1] + t * (line[i][1] - from[1]),
      ];
      samples.push(from);
      length -= left;
      left = spacing;
    }
    left -= length;
  }
  if (left < spacing) samples.push(line[line.length - 1]);
  return samples;
}

function nodeFinder({ at }: Network, reach: number) {
  const cells = new Map<string, number[]>();
  const cellOf = ([x, y]: Point) => [
    Math.floor(x / reach),
    Math.floor(y / reach),
  ];
  at.forEach((point, node) => {
    const key = cellOf(point).join();
    const cell = cells.get(key);
    if (cell) cell.push(node);
    else cells.set(key, [node]);
  });
  return (point: Point) => {
    const [column, row] = cellOf(point);
    const around = [-1, 0, 1].flatMap((i) =>
      [-1, 0, 1].flatMap((j) => cells.get(`${column + i},${row + j}`) ?? []),
    );
    return around.sort((a, b) => a - b);
  };
}

function findCandidates(
  network: Network,
  nodes: number[],
  point: Point,
  slack: number,
) {
  const nearest = new Map<number, Candidate>();
  nodes.forEach((node) => {
    const at = network.at[node];
    const [dx, dy] = [at[0] - point[0], at[1] - point[1]];
    const off = Math.hypot(dx, dy);
    if (off > slack * REACH) return;
    const cost = (off / slack) ** 2 / 2;
    const way = network.ways[node];
    if (cost < (nearest.get(way)?.cost ?? Infinity))
      nearest.set(way, { at, node, cost });
  });
  if (!nearest.size) return [{ at: point, node: null, cost: 0 }];
  return [...nearest.values()]
    .sort((a, b) => a.cost - b.cost)
    .slice(0, MAX_CANDIDATES);
}

function pushOrdered(queue: [number, number][], entry: [number, number]) {
  let low = 0;
  let high = queue.length;
  while (low < high) {
    const middle = (low + high) >> 1;
    if (queue[middle][0] > entry[0]) low = middle + 1;
    else high = middle;
  }
  queue.splice(low, 0, entry);
}

function tracePaths(
  network: Network,
  from: number,
  targets: Set<number>,
  limit: number,
): Map<number, Trace> {
  const metresTo = new Map([[from, 0]]);
  const cameFrom = new Map<number, number>();
  const found = new Map<number, Trace>();
  const queue: [number, number][] = [[0, from]];
  while (queue.length && found.size < targets.size) {
    const [metres, node] = queue.pop() ?? [Infinity, from];
    if (metres > limit) break;
    if (metres > (metresTo.get(node) ?? Infinity)) continue;
    if (targets.has(node)) {
      const nodes = [node];
      for (let at = cameFrom.get(node); at !== undefined; at = cameFrom.get(at))
        nodes.push(at);
      found.set(node, { metres, nodes: nodes.reverse() });
    }
    for (const { to, metres: length } of network.links[node]) {
      if (metres + length >= (metresTo.get(to) ?? Infinity)) continue;
      metresTo.set(to, metres + length);
      cameFrom.set(to, node);
      pushOrdered(queue, [metres + length, to]);
    }
  }
  return found;
}

function removeSpurs(line: Point[], longest: number): Point[] {
  const kept = [...line];
  for (let tip = 1; tip < kept.length - 1; tip++) {
    let reach = 0;
    let metres = 0;
    while (
      kept[tip - reach - 1] &&
      kept[tip + reach + 1] &&
      distance(kept[tip - reach - 1], kept[tip + reach + 1]) < 0.01
    ) {
      metres += distance(kept[tip - reach], kept[tip - reach - 1]);
      reach++;
    }
    if (reach && metres <= longest) {
      kept.splice(tip - reach, reach * 2);
      tip = Math.max(0, tip - reach - 1);
    }
  }
  return kept;
}

export const fingerSlack = (metresPerPixel: number) =>
  Math.min(MAX_SLACK, Math.max(MIN_SLACK, metresPerPixel * FINGER_PIXELS));

export function moveToRoads(route: LatLon[], elements: OsmElement[]) {
  const { toMetres } = projection(route[0]);
  const isNear = nearLine(route.map(toMetres), ROAD_WIDTH * REACH);
  return snapToPaths(route, elements, ROAD_WIDTH, isNear);
}

export function snapToPaths(
  drawn: LatLon[],
  elements: OsmElement[],
  slack: number,
  isAllowed: (point: Point) => boolean = () => true,
): LatLon[] {
  const { toMetres, toDegrees } = projection(drawn[0]);
  const network = buildNetwork(elements, toMetres, isAllowed);
  const samples = sampleLine(drawn.map(toMetres), slack * 2.5);
  const nodesNear = nodeFinder(network, slack * REACH);
  type Step = Candidate & { total: number; before: number; via: Point[] };
  const steps: Step[][] = [];
  for (const sample of samples) {
    const candidates = findCandidates(
      network,
      nodesNear(sample),
      sample,
      slack,
    );
    const previous = steps[steps.length - 1];
    if (!previous) {
      steps.push(
        candidates.map((candidate) => ({
          ...candidate,
          total: candidate.cost,
          before: -1,
          via: [candidate.at],
        })),
      );
      continue;
    }
    const targets = new Set(
      candidates.flatMap(({ node }) => (node === null ? [] : [node])),
    );
    const next = candidates.map((candidate): Step => ({
      ...candidate,
      total: Infinity,
      before: -1,
      via: [],
    }));
    previous.forEach((from, before) => {
      const straight = distance(from.at, sample);
      const traces =
        from.node === null
          ? null
          : tracePaths(
              network,
              from.node,
              targets,
              straight * DETOUR + EXTRA_REACH,
            );
      for (const step of next) {
        const trace = step.node === null ? null : traces?.get(step.node);
        const isOffPath = step.node === null || from.node === null;
        const direct = distance(from.at, step.at);
        const pathCost = trace
          ? Math.abs(trace.metres - direct) / slack
          : Infinity;
        const gapCost = isOffPath ? 0 : NO_PATH_COST;
        const total = from.total + step.cost + Math.min(pathCost, gapCost);
        if (total >= step.total) continue;
        step.total = total;
        step.before = before;
        step.via =
          trace && pathCost <= gapCost
            ? trace.nodes.map((node) => network.at[node])
            : [step.at];
      }
    });
    steps.push(next);
  }
  const line: Point[] = [];
  const last = steps[steps.length - 1];
  let at = last.indexOf(last.reduce((a, b) => (b.total < a.total ? b : a)));
  for (let i = steps.length - 1; i >= 0; i--) {
    line.unshift(...steps[i][at].via);
    at = steps[i][at].before;
  }
  const distinct = line.filter(
    (point, i) => i === 0 || distance(point, line[i - 1]) > 0.01,
  );
  return removeSpurs(distinct, slack * 3).map(toDegrees);
}

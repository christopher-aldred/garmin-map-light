import { describe, expect, it } from "vitest";
import { cellsAround, makeMapStore, type Box } from "../lib/map-cells.js";
import {
  makeRoutePack,
  nearestOnLine,
  projection,
  type OsmElement,
  type Point,
} from "../lib/route-pack.js";
import {
  fingerSlack,
  moveToRoads,
  sampleLine,
  snapToPaths,
} from "../lib/snap.js";

const { toDegrees, toMetres } = projection({ lat: 53, lon: -1.6 });

function mapOf(...ways: { points: Point[]; tags?: Record<string, string> }[]) {
  const ids = new Map<string, number>();
  const elements: OsmElement[] = [];
  ways.forEach(({ points, tags = { highway: "path" } }, way) => {
    const nodes = points.map((point) => {
      const id = ids.get(String(point)) ?? ids.size + 1;
      if (!ids.has(String(point)))
        elements.push({ type: "node", id, ...toDegrees(point) });
      ids.set(String(point), id);
      return id;
    });
    elements.push({ type: "way", id: 1000 + way, nodes, tags });
  });
  return elements;
}

function snap(drawn: Point[], map: OsmElement[]) {
  const line = snapToPaths(drawn.map(toDegrees), map, 15).map(toMetres);
  const rounded = line.map(([x, y]): Point => [
    Math.round(x) + 0,
    Math.round(y) + 0,
  ]);
  return rounded.filter(([x, y], i) => {
    const [before, after] = [rounded[i - 1], rounded[i + 1]];
    if (!before || !after) return true;
    const [ax, ay, bx, by] = [
      x - before[0],
      y - before[1],
      after[0] - x,
      after[1] - y,
    ];
    return Math.abs(ax * by - ay * bx) > 40 || ax * bx + ay * by < 0;
  });
}

const pairs = (flat: number[]) =>
  Array.from({ length: flat.length / 2 }, (_, i): Point => [
    flat[i * 2],
    flat[i * 2 + 1],
  ]);
const wobble = (points: Point[]) =>
  points.map(([x, y], i): Point => [x + (i % 2 ? 9 : -8), y + (i % 3) * 5 - 5]);
const between = (a: Point, b: Point): Point[] =>
  Array.from({ length: 11 }, (_, i) => [
    a[0] + ((b[0] - a[0]) * i) / 10,
    a[1] + ((b[1] - a[1]) * i) / 10,
  ]);

const crossroads = mapOf(
  {
    points: [
      [0, 0],
      [0, 300],
      [0, 600],
    ],
  },
  {
    points: [
      [-300, 300],
      [0, 300],
      [300, 300],
    ],
    tags: { highway: "residential" },
  },
);

describe("snapping a planned route", () => {
  it("moves it from the pavement to the road and its map line", () => {
    const road: Point[] = [
      [0, 0],
      [60, 9],
      [120, 0],
      [200, 14],
      [300, 0],
    ];
    const pavement = road.map(([x, y]): Point => [x, y + 7]);
    const map = mapOf(
      { points: road, tags: { highway: "residential" } },
      {
        points: pavement,
        tags: { highway: "footway", footway: "sidewalk" },
      },
    );
    const line = moveToRoads(pavement.map(toDegrees), map);
    const near = line.map((at) => nearestOnLine(toMetres(at), road).off);
    expect(Math.max(...near)).toBeLessThan(0.1);
    const { route, roads, paths } = makeRoutePack("Walk", line, map);
    expect(paths).toEqual([]);
    const drawn = roads.map((flat) => pairs(flat.slice(4)));
    for (const point of sampleLine(pairs(route), 2))
      expect(
        Math.min(...drawn.map((piece) => nearestOnLine(point, piece).off)),
      ).toBeLessThan(1);
  });

  it("stays beside the plan instead of taking the road round a square", () => {
    const planned = between([0, 0], [200, 0]);
    const map = mapOf({
      points: [
        [0, 0],
        [40, 0],
        [40, 50],
        [100, 50],
        [100, 0],
        [200, 0],
      ],
      tags: { highway: "residential" },
    });
    const line = moveToRoads(planned.map(toDegrees), map).map(toMetres);
    const strays = line.map((point) => nearestOnLine(point, planned).off);
    expect(Math.max(...strays)).toBeLessThan(25);
  });
});

describe("snapping a drawn line", () => {
  it("follows the paths and takes the drawn turn at a junction", () => {
    const drawn = wobble([
      ...between([0, 0], [0, 300]),
      ...between([0, 300], [300, 300]),
    ]);
    const line = snap(drawn, crossroads);
    expect(line).toHaveLength(3);
    expect(line[1]).toEqual([0, 300]);
    expect(line[2][1]).toBe(300);
    expect(line[2][0]).toBeGreaterThan(270);
  });

  it("allows for a finger's width, but not for more than 120 m zoomed out", () => {
    expect([0.3, 5, 11, 47].map(fingerSlack)).toEqual([6, 50, 110, 120]);
  });

  it("keeps an out-and-back along the same path", () => {
    const drawn = wobble([
      ...between([0, 12], [0, 480]),
      ...between([0, 480], [0, 12]),
    ]);
    const highest = Math.max(...snap(drawn, crossroads).map(([, y]) => y));
    const line = snap(drawn, crossroads);
    expect(highest).toBeGreaterThan(450);
    expect(line[line.length - 1][1]).toBeLessThan(40);
  });

  it("keeps the drawn line where there is no path, or only a closed one", () => {
    const drawn = between([1000, 0], [1000, 300]);
    expect(snap(drawn, crossroads)).toEqual([
      [1000, 0],
      [1000, 300],
    ]);
    const closed: Record<string, string>[] = [
      { highway: "motorway" },
      { highway: "path", access: "private" },
      { highway: "path", foot: "no" },
    ];
    for (const tags of closed)
      expect(
        snap(
          drawn,
          mapOf({
            points: [
              [1010, 0],
              [1010, 300],
            ],
            tags,
          }),
        ),
      ).toEqual([
        [1000, 0],
        [1000, 300],
      ]);
  });

  it("crosses a short gap between paths instead of a long way round", () => {
    const map = mapOf(
      {
        points: [
          [0, 0],
          [0, 150],
        ],
      },
      {
        points: [
          [0, 190],
          [0, 400],
        ],
      },
    );
    const line = snap(between([0, 0], [0, 400]), map);
    expect(line[line.length - 1][1]).toBeGreaterThan(385);
    expect(line.every(([x]) => x === 0)).toBe(true);
  });
});

describe("loading the map in squares", () => {
  const start = { lat: 53.01, lon: -1.595 };

  it("loads only the squares near the route, once each, without repeats", async () => {
    const boxes: Box[] = [];
    const store = makeMapStore(async (box) => {
      boxes.push(box);
      return [{ type: "node", id: 1, lat: 53, lon: -1.6 }];
    });
    const route = [start, { lat: 53.05, lon: -1.595 }];
    expect(await store(route, 100)).toHaveLength(1);
    expect(boxes).toHaveLength(cellsAround(route, [100]).length);
    const before = boxes.length;
    await store(route, 100);
    expect(boxes).toHaveLength(before);
    expect(before).toBeLessThan(8);
  });

  it("quarters a square that is too big, and refuses a huge route", async () => {
    let id = 0;
    const store = makeMapStore(async (box) =>
      box.north - box.south > 0.015
        ? "too big"
        : [{ type: "node", id: id++, lat: box.north, lon: box.west }],
    );
    const elements = await store([{ lat: 53.01, lon: -1.605 }], 100);
    expect(elements).toHaveLength(4);
    expect(cellsAround([start], [50_000, 100])).toEqual(
      cellsAround([start], [100]),
    );
    expect(() => cellsAround([start, { lat: 55, lon: 2 }], [100])).toThrow(
      "too much ground",
    );
  });
});

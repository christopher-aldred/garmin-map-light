import { MAX_STORED_BYTES } from "../lib/stored-route.js";
import { describe, expect, it } from "vitest";
import {
  countPoints,
  joinWays,
  makeRoutePack,
  FAR_MARGIN,
  MARGIN,
  MAX_FAR_POINTS,
  MAX_POINTS,
  MAX_POLYGON_POINTS,
  readGpx,
  routeName,
  storedBytes,
  type OsmElement,
} from "../lib/route-pack.js";

const METRES_PER_DEGREE = 111195;
const at = (x: number, y: number) => ({
  lat: y / METRES_PER_DEGREE,
  lon: x / METRES_PER_DEGREE,
});

function mapOf(
  ...ways: { points: [number, number][]; tags: Record<string, string> }[]
): OsmElement[] {
  const ids = new Map<string, number>();
  const elements: OsmElement[] = [];
  ways.forEach(({ points, tags }, way) => {
    const nodes = points.map(([x, y]) => {
      const key = `${x},${y}`;
      const id = ids.get(key) ?? ids.size + 1;
      if (!ids.has(key)) elements.push({ type: "node", id, ...at(x, y) });
      ids.set(key, id);
      return id;
    });
    elements.push({ type: "way", id: 100000 + way, nodes, tags });
  });
  return elements;
}

const path = { highway: "path" };
const road = { highway: "residential" };
const corner = [at(0, 0), at(0, 200), at(200, 200)];

describe("far map", () => {
  const ends = (lines: number[][] = []) =>
    lines.flatMap((line) => [line.slice(4, 6).join(), line.slice(-2).join()]);
  const zigzag = (from: number, to: number): [number, number][] =>
    Array.from({ length: (to - from) / 10 + 1 }, (_, i) => [
      from + i * 10,
      100 + (i % 2) * 6,
    ]);

  it("carries on a road where the detailed map stops, without a gap", () => {
    const map = mapOf({ points: zigzag(0, 1600), tags: road });
    const { roads, far } = makeRoutePack("Walk", corner, map);
    const near = ends(roads);
    expect(far?.roads).toHaveLength(1);
    expect(ends(far?.roads).some((end) => near.includes(end))).toBe(true);
    expect(
      countPoints({
        ...makeRoutePack("", corner, []),
        roads: far?.roads ?? [],
      }),
    ).toBeLessThan(8);
  });

  it("keeps roads and woods out to its edge, but no car parks", () => {
    const line: [number, number][] = [
      [500, -100],
      [500, 300],
    ];
    const wood: [number, number][] = [
      [600, 0],
      [800, 0],
      [800, 200],
      [600, 0],
    ];
    const { roads, woods, far } = makeRoutePack(
      "Walk",
      corner,
      mapOf(
        { points: line, tags: road },
        { points: line, tags: { highway: "service" } },
        { points: line, tags: path },
        { points: wood, tags: { natural: "wood" } },
        { points: line.map(([x, y]) => [x + 500, y]), tags: road },
      ),
    );
    expect([roads, woods]).toEqual([[], []]);
    expect(far?.roads).toEqual([[500, -100, 500, 300, 500, 300, 500, -100]]);
    expect(far?.paths).toHaveLength(1);
    expect(far?.woods).toHaveLength(1);
  });

  it("gives roads room before paths, and stays small", () => {
    const ways = Array.from({ length: 1200 }, (_, i) => ({
      points: [
        [550 + (i % 40) * 5, i],
        [553 + (i % 40) * 5, i + 0.5],
      ] as [number, number][],
      tags: i % 2 ? road : path,
    }));
    const { far } = makeRoutePack("Walk", corner, mapOf(...ways));
    const points = 2 * ((far?.roads.length ?? 0) + (far?.paths.length ?? 0));
    expect(points).toBeLessThanOrEqual(MAX_FAR_POINTS);
    expect(far?.roads.length).toBeGreaterThan(far?.paths.length ?? 0);
  });
});

describe("route pack", () => {
  it("reads tracks and routes in whole metres from the start", () => {
    const track = readGpx(
      '<gpx><trkpt lat="1" lon="2"><ele>5</ele></trkpt><trkpt lon="2.001" lat="1"/></gpx>',
    );
    expect(track).toEqual([
      { lat: 1, lon: 2 },
      { lat: 1, lon: 2.001 },
    ]);
    expect(
      readGpx("<rtept lat='1' lon='2'/><rtept lat='3' lon='4'/>"),
    ).toHaveLength(2);
    expect(() => readGpx("<gpx/>")).toThrow("no track or route");
    expect(makeRoutePack("Walk", track, [])).toMatchObject({
      name: "Walk",
      origin: [1000000, 2000000],
      route: [0, 0, 111, 0],
    });
  });

  it("finds turns at junctions and sharp corners", () => {
    const along: [number, number][] = [
      [0, 0],
      [0, 200],
      [0, 400],
    ];
    const ahead = { points: along, tags: path };
    const right = (tags: Record<string, string>) => ({
      points: [
        [0, 200],
        [200, 200],
      ] as [number, number][],
      tags,
    });
    const turns = (route: typeof corner, map: OsmElement[]) =>
      makeRoutePack("", route, map).turns;

    expect(turns(corner, mapOf(ahead, right(path)))).toEqual([200, 1, 0]);
    expect(turns(corner, mapOf(ahead, right(road)))).toEqual([200, 1, 1]);
    expect(turns([...corner].reverse(), mapOf(ahead, right(path)))).toEqual([
      200, -1, 0,
    ]);
    expect(turns([at(0, 0), at(0, 400)], mapOf(ahead, right(path)))).toEqual(
      [],
    );
    const bendOnly: [number, number][] = [
      [0, 0],
      [0, 200],
      [200, 200],
    ];
    expect(turns(corner, mapOf({ points: bendOnly, tags: path }))).toEqual([
      200, 1, 0,
    ]);
    expect(turns(corner, [])).toEqual([200, 1, 0]);
  });

  it("ignores gentle bends and wobbles in a recording", () => {
    const turns = (points: [number, number][]) =>
      makeRoutePack(
        "",
        points.map(([x, y]) => at(x, y)),
        [],
      ).turns;
    const gentle = turns([
      [0, 0],
      [0, 200],
      [120, 400],
    ]);
    const wobble = turns([
      [0, 0],
      [0, 200],
      [6, 208],
      [0, 216],
      [0, 400],
    ]);
    expect(gentle).toEqual([]);
    expect(wobble).toEqual([]);
  });

  it("cuts the map to the area and the watch's limits", () => {
    const circle = Array.from({ length: 401 }, (_, i): [number, number] => {
      const angle = ((i % 400) * Math.PI) / 200;
      return [900 * Math.cos(angle), 900 * Math.sin(angle)];
    });
    const zigzags = Array.from({ length: 40 }, (_, row) => ({
      points: Array.from({ length: 100 }, (_, i): [number, number] => [
        i * 8 - 300,
        row * 15 - 250 + (i % 2) * 14,
      ]),
      tags: path,
    }));
    const pack = makeRoutePack(
      "",
      corner,
      mapOf({ points: circle, tags: { natural: "wood" } }, ...zigzags),
    );
    expect(countPoints(pack)).toBeLessThanOrEqual(MAX_POINTS);
    expect(storedBytes(pack)).toBeLessThanOrEqual(MAX_STORED_BYTES);
    expect(pack.woods).toHaveLength(1);
    for (const [minX, minY, maxX, maxY, ...points] of [
      ...pack.woods,
      ...pack.paths,
    ]) {
      expect(points.length / 2).toBeLessThanOrEqual(MAX_POLYGON_POINTS);
      expect(Math.min(minX, minY)).toBeGreaterThanOrEqual(-MARGIN);
      expect(Math.max(maxX, maxY)).toBeLessThanOrEqual(200 + MARGIN);
    }
  });

  it("leaves pavements and driveways off the map", () => {
    const beside = (x: number, tags: Record<string, string>) => ({
      points: [
        [x, 0],
        [x, 200],
      ] as [number, number][],
      tags,
    });
    const pack = makeRoutePack(
      "Street",
      corner,
      mapOf(
        beside(5, road),
        beside(8, { highway: "footway", footway: "sidewalk" }),
        beside(20, { highway: "service", service: "driveway" }),
        beside(40, path),
      ),
    );
    expect(pack.roads).toHaveLength(1);
    expect(pack.paths).toHaveLength(1);
  });

  it("joins ways that meet end to end into one line", () => {
    expect(
      joinWays([
        [1, 2],
        [4, 3],
        [2, 3],
        [7, 8],
      ]),
    ).toEqual([
      [4, 3, 2, 1],
      [8, 7],
    ]);
  });

  it("keeps the nearest streets when a town has too many", () => {
    const streets = Array.from({ length: 3000 }, (_, i) => {
      const x = (i % 60) * 4 - 20;
      const y = Math.floor(i / 60) * 5;
      return {
        points: [
          [x, y],
          [x + 3, y + 3],
        ] as [number, number][],
        tags: road,
      };
    });
    const pack = makeRoutePack("Town", corner, mapOf(...streets));
    expect(countPoints(pack)).toBeLessThanOrEqual(MAX_POINTS);
    expect(storedBytes(pack)).toBeLessThanOrEqual(MAX_STORED_BYTES);
    expect(pack.roads.length).toBeGreaterThan(300);
    const nearest = pack.roads.some(([minX, minY]) => minX === 0 && minY < 200);
    expect(nearest).toBe(true);
  });

  it("limits how many points a long route has", () => {
    const zigzag = Array.from({ length: 1500 }, (_, i) =>
      at((i % 2) * 30, i * 10),
    );
    const { route } = makeRoutePack("Zigzag", zigzag, []);
    expect(route.length / 2).toBeLessThanOrEqual(1000);
    expect(route.slice(0, 2)).toEqual([0, 0]);
  });

  it("joins the parts of a split lake", () => {
    const elements = mapOf(
      {
        points: [
          [0, 50],
          [50, 50],
          [50, 100],
        ],
        tags: {},
      },
      {
        points: [
          [0, 50],
          [0, 100],
          [50, 100],
        ],
        tags: {},
      },
    );
    elements.push({
      type: "relation",
      id: 1,
      tags: { natural: "water" },
      members: [100000, 100001].map((ref) => ({
        type: "way",
        ref,
        role: "outer",
      })),
    });
    expect(makeRoutePack("", corner, elements).water).toHaveLength(1);
  });

  it("reads the route's own name", () => {
    expect(routeName("<gpx><trk><name>Froggatt</name></trk></gpx>")).toBe(
      "Froggatt",
    );
    expect(routeName("<gpx><wpt><name>Car park</name></wpt></gpx>")).toBeNull();
  });
});

import { describe, expect, it } from "vitest";
import { findPlaces, MAX_PLACES, PLACE_KINDS } from "../lib/places.js";
import type { OsmElement, Point } from "../lib/route-pack.js";

type Tags = Record<string, string>;
const route: Point[] = [
  [0, 0],
  [0, 1000],
];

function find(places: [Point, Tags][], extra: OsmElement[] = []) {
  const nodes = new Map(places.map(([at], id) => [id, at]));
  const elements = places.map(([, tags], id) => ({ type: "node", id, tags }));
  const found = findPlaces([...elements, ...extra], nodes, route);
  return Array.from({ length: found.length / 3 }, (_, i) => ({
    kind: PLACE_KINDS[found[i * 3]],
    at: found.slice(i * 3 + 1, i * 3 + 3),
  }));
}
const kindsOf = (...tags: Tags[]) =>
  find(tags.map((tag, i) => [[10, i * 50], tag])).map(({ kind }) => kind);

describe("places", () => {
  it("knows each kind of place, most important first", () => {
    const tags: Tags[] = [
      { amenity: "parking" },
      { amenity: "place_of_worship", religion: "christian" },
      { tourism: "camp_site" },
      { tourism: "viewpoint" },
      { natural: "cave_entrance" },
      { historic: "ruins" },
      { historic: "castle", ruins: "yes" },
      { man_made: "lighthouse" },
      { man_made: "survey_point" },
      { natural: "peak" },
    ];
    expect(kindsOf(...tags)).toEqual(PLACE_KINDS);
  });

  it("counts hill forts and castles as forts, but not stately homes", () => {
    const hillFort = {
      historic: "archaeological_site",
      archaeological_site: "fortification",
    };
    expect(kindsOf({ historic: "fort" }, hillFort)).toEqual(["fort", "fort"]);
    const dig = { historic: "archaeological_site" };
    expect(kindsOf({ historic: "castle", castle_type: "manor" }, dig)).toEqual(
      [],
    );
  });

  it("leaves out bench marks and ruined walls and paths", () => {
    const benchMark = { man_made: "survey_point", benchmark: "yes" };
    const wall = { barrier: "wall", ruins: "yes" };
    const path = { highway: "path", ruins: "yes" };
    expect(kindsOf(benchMark, wall, path)).toEqual([]);
  });

  it("leaves out private and roadside parking and other faiths", () => {
    const parking = { amenity: "parking" };
    const tags: Tags[] = [
      { ...parking, access: "private" },
      { ...parking, access: "customers" },
      { ...parking, parking: "street_side" },
      { amenity: "place_of_worship", religion: "muslim" },
    ];
    expect(kindsOf(...tags)).toEqual([]);
    expect(kindsOf({ ...parking, access: "yes" })).toEqual(["parking"]);
  });

  it("puts an area's icon in its middle", () => {
    const corners: Point[] = [
      [20, 100],
      [60, 100],
      [60, 200],
      [20, 200],
    ];
    const outline = { type: "way", id: 9, nodes: [0, 1, 2, 3, 0] };
    const site = { tourism: "camp_site" };
    const bare = corners.map((at): [Point, Tags] => [at, {}]);
    const middle = [{ kind: "campsite", at: [40, 150] }];
    expect(find(bare, [{ ...outline, tags: site }])).toEqual(middle);
    const members = [{ type: "way", ref: 9, role: "outer" }];
    const relation = { type: "relation", id: 5, tags: site, members };
    expect(find(bare, [outline, relation])).toEqual(middle);
  });

  it("keeps places near the route, once each, up to a limit", () => {
    const church = { amenity: "place_of_worship" };
    const places: [Point, Tags][] = [
      [[310, 500], church],
      [[90, 500], church],
      [[80, 500], church],
    ];
    expect(find(places)).toEqual([{ kind: "church", at: [80, 500] }]);
    const parkings = Array.from({ length: 100 }, (_, i): [Point, Tags] => [
      [(i % 5) * 50, Math.floor(i / 5) * 50],
      { amenity: "parking" },
    ]);
    const kept = find([...parkings, [[250, 500], { natural: "peak" }]]);
    expect(kept).toHaveLength(MAX_PLACES);
    expect(kept[0].kind).toBe("peak");
  });
});

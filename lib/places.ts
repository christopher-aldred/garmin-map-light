import {
  distance,
  MARGIN,
  nearestOnLine,
  placeNodes,
  type LatLon,
  type OsmElement,
  type Point,
} from "./route-pack.js";

type Tags = Record<string, string>;

export const PLACE_KINDS = [
  "peak",
  "trig",
  "lighthouse",
  "fort",
  "ruins",
  "cave",
  "viewpoint",
  "campsite",
  "church",
  "parking",
] as const;
type PlaceKind = (typeof PLACE_KINDS)[number];

export const MAX_PLACES = 60;
const SAME_PLACE = 40;
const CLOSED = new Set(
  "private no customers permit residents employees delivery".split(" "),
);
const ROADSIDE = new Set(["street_side", "lane", "on_kerb", "half_on_kerb"]);
const HOUSES = new Set(["stately", "manor", "palace"]);

const isHillFort = (tags: Tags) =>
  [tags.archaeological_site, tags.site_type].some(
    (type) => type === "hillfort" || type === "fortification",
  );
const isFort = (tags: Tags) =>
  tags.historic === "fort" ||
  (tags.historic === "castle" && !HOUSES.has(tags.castle_type)) ||
  (tags.historic === "archaeological_site" && isHillFort(tags));
const isLine = (tags: Tags) =>
  Boolean(tags.barrier ?? tags.highway ?? tags.waterway);
const isRuin = (tags: Tags) =>
  !isLine(tags) &&
  (tags.historic === "ruins" ||
    tags.building === "ruins" ||
    (tags.ruins !== undefined && tags.ruins !== "no"));
const isTrigPoint = (tags: Tags) =>
  tags.man_made === "survey_point" && tags.benchmark !== "yes";
const isChurch = (tags: Tags) =>
  tags.amenity === "place_of_worship" &&
  (tags.religion ?? "christian") === "christian";

function kindOf(tags: Tags): PlaceKind | null {
  if (tags.natural === "peak") return "peak";
  if (isTrigPoint(tags)) return "trig";
  if (tags.man_made === "lighthouse") return "lighthouse";
  if (isFort(tags)) return "fort";
  if (isRuin(tags)) return "ruins";
  if (tags.natural === "cave_entrance") return "cave";
  if (tags.tourism === "viewpoint") return "viewpoint";
  if (isChurch(tags)) return "church";
  if (CLOSED.has(tags.access)) return null;
  if (tags.tourism === "camp_site") return "campsite";
  if (tags.amenity === "parking" && !ROADSIDE.has(tags.parking))
    return "parking";
  return null;
}

function middleOf(points: Point[]): Point {
  const xs = points.map(([x]) => x);
  const ys = points.map(([, y]) => y);
  return [
    (Math.min(...xs) + Math.max(...xs)) / 2,
    (Math.min(...ys) + Math.max(...ys)) / 2,
  ];
}

export function findPlaces(
  elements: OsmElement[],
  nodes: Map<number, Point>,
  route: Point[],
): number[] {
  const ways = new Map(
    elements.flatMap(({ type, id, nodes: ids }) =>
      type === "way" && ids ? [[id, ids] as const] : [],
    ),
  );
  const nodesOf = ({ type, id, members = [] }: OsmElement) => {
    if (type === "node") return [id];
    if (type === "way") return ways.get(id) ?? [];
    return members.flatMap((member) =>
      member.type === "way" ? (ways.get(member.ref) ?? []) : [],
    );
  };
  const near = elements
    .flatMap((element) => {
      const kind = element.tags && kindOf(element.tags);
      if (!kind) return [];
      const points = placeNodes(nodesOf(element), nodes);
      if (!points.length) return [];
      const at = middleOf(points);
      const { off } = nearestOnLine(at, route);
      return [{ rank: PLACE_KINDS.indexOf(kind), at, off }];
    })
    .filter(({ off }) => off <= MARGIN)
    .sort((a, b) => a.rank - b.rank || a.off - b.off);
  const kept: typeof near = [];
  for (const place of near) {
    const isRepeat = kept.some(
      ({ rank, at }) =>
        rank === place.rank && distance(at, place.at) < SAME_PLACE,
    );
    if (!isRepeat && kept.length < MAX_PLACES) kept.push(place);
  }
  return kept.flatMap(({ rank, at }) => [rank, ...at.map(Math.round)]);
}

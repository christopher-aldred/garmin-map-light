import type { LatLon } from "../lib/route-pack.js";

const LEAST_CONFIDENCE = 0.7;
const COMPANY_RECORDS = "BrightQuery";
const COUNTRIES = ["GB", "IM", "JE", "GG"];
const TILE_LAT = 0.25;
const TILE_LON = 0.4;
const BRITISH_WORDS: Record<string, string> = {
  gastropub: "pub",
  campground: "campsite",
  parking: "car park",
  parking_lot: "car park",
  parking_garage: "car park",
  gas_station: "petrol",
  movie_theater: "cinema",
  pharmacy: "chemist",
  grocery_store: "supermarket",
  fast_food_restaurant: "takeaway",
};

export type OverturePlace = {
  names?: { primary?: string };
  addresses?: {
    freeform?: string;
    locality?: string;
    postcode?: string;
    country?: string;
  }[];
  basic_category?: string;
  taxonomy?: { primary?: string };
  confidence?: number;
  operating_status?: string;
  bbox: { xmin: number; ymin: number };
  sources?: { property?: string; dataset: string }[];
};
export type Business = {
  name: string;
  area: string;
  kinds: string[];
  at: LatLon;
};

export function readBusiness(row: OverturePlace): Business | null {
  const name = row.names?.primary;
  const address = row.addresses?.[0];
  const isPremises = row.sources?.some(
    ({ property, dataset }) => !property && dataset !== COMPANY_RECORDS,
  );
  if (
    !name ||
    !isPremises ||
    !COUNTRIES.includes(address?.country ?? "") ||
    (row.confidence ?? 0) < LEAST_CONFIDENCE ||
    row.operating_status?.endsWith("closed")
  )
    return null;
  const parts = [address?.freeform, address?.locality, address?.postcode];
  const kinds = [row.basic_category, row.taxonomy?.primary];
  return {
    name,
    area: parts.filter(Boolean).join(", "),
    kinds: kinds.filter((kind) => kind !== undefined && kind !== null),
    at: { lat: row.bbox.ymin, lon: row.bbox.xmin },
  };
}

const plain = (text: string) =>
  text
    .toLowerCase()
    .replace(/['’]/g, "")
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();
const tileRow = (lat: number) => Math.floor(lat / TILE_LAT);
const tileColumn = (lon: number) => Math.floor(lon / TILE_LON) + 1000;
const tileName = (row: number, column: number) => `t${row}x${column}`;

export function wordsOf({ name, kinds, area, at }: Business) {
  const british = kinds.map((kind) => BRITISH_WORDS[kind] ?? "");
  return {
    name: plain(name),
    kind: plain([...new Set([...kinds, ...british])].join(" ")),
    area: plain(area.split(", ").slice(-2).join(" ")),
    tile: tileName(tileRow(at.lat), tileColumn(at.lon)),
  };
}

const oneOf = (word: string) => word.replace(/s$/, "");

export function matchFor(text: string, near?: LatLon, isLoose = false) {
  const words = plain(text).split(" ").filter(Boolean);
  if (!words.length) return "";
  const match = words
    .map((word) => {
      const exact = `{name kind area} : ("${word}" OR "${word}s")`;
      return isLoose ? `(${exact} OR kind : "${oneOf(word)}")` : exact;
    })
    .join(" AND ");
  if (!near) return match;
  const tiles = [-1, 0, 1].flatMap((down) =>
    [-1, 0, 1].map((across) =>
      tileName(tileRow(near.lat) + down, tileColumn(near.lon) + across),
    ),
  );
  return `${match} AND tile : (${tiles.join(" OR ")})`;
}

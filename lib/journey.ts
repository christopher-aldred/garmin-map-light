import { lineLength, type LatLon } from "./route-pack.js";
import type { Sport } from "./stored-route.js";

export type Place = { name: string; detail: string; at: LatLon };

const SEARCH = "https://nominatim.openstreetmap.org/search";
const ROUTER = "https://routing.openstreetmap.de";
const NEAR_DEGREES = 0.15;
const AREA_DEGREES = 0.5;
const MOST_ASKED = 40;
const MOST_NEAR = 6;
const MOST_WIDE = 2;
const SAME_PLACE_METRES = 300;
export const FURTHEST_KM = 100;
const SHORTEST_METRES = 30;

function searchUrl(text: string, { lat, lon }: LatLon, nearOnly: boolean) {
  const reach = nearOnly ? NEAR_DEGREES : AREA_DEGREES;
  const wide = reach / Math.cos((lat * Math.PI) / 180);
  const box = [lon - wide, lat + reach, lon + wide, lat - reach];
  const asked = new URLSearchParams({
    q: text,
    format: "jsonv2",
    limit: String(MOST_ASKED),
    bounded: nearOnly ? "1" : "0",
    viewbox: box.map((side) => side.toFixed(2)).join(),
  });
  return `${SEARCH}?${asked}`;
}

export const nearUrl = (text: string, here: LatLon) =>
  searchUrl(text, here, true);
export const wideUrl = (text: string, here: LatLon) =>
  searchUrl(text, here, false);

export type Found = {
  name?: string;
  display_name: string;
  lat: string;
  lon: string;
};

export type ListedBusiness = LatLon & { name: string; area: string };

export const businessUrl = (text: string, { lat, lon }: LatLon) =>
  `/api/businesses?${new URLSearchParams({ q: text, lat: String(lat), lon: String(lon) })}`;

type FoundPlace = Place & { metres: number };

function placeAt(
  at: LatLon,
  name: string,
  area: string,
  here: LatLon,
): FoundPlace {
  const metres = lineLength([here, at]);
  const away = `${(metres / 1000).toFixed(1)} km away`;
  return { name, detail: area ? `${away}, ${area}` : away, at, metres };
}

const readFound = (found: Found[], here: LatLon): FoundPlace[] =>
  found.map(({ name, display_name, lat, lon }) => {
    const parts = display_name.split(", ");
    const title = name || parts.slice(0, 2).join(" ");
    const area = parts.slice(name ? 1 : 2, name ? 4 : 5).join(", ");
    return placeAt({ lat: Number(lat), lon: Number(lon) }, title, area, here);
  });

const readBusinesses = (businesses: ListedBusiness[], here: LatLon) =>
  businesses.map(({ name, area, lat, lon }) =>
    placeAt({ lat, lon }, name, area, here),
  );

const nearestFirst = (places: FoundPlace[]) =>
  [...places].sort((a, b) => a.metres - b.metres);

const plainName = (name: string) =>
  name
    .toLowerCase()
    .replace(/['’]/g, "")
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();

function isBranchOf(branch: FoundPlace, place: FoundPlace) {
  const [name, short] = [plainName(branch.name), plainName(place.name)];
  const address = plainName(branch.detail).split(" ");
  const isSameName =
    name === short ||
    (name.startsWith(`${short} `) &&
      name
        .slice(short.length + 1)
        .split(" ")
        .every((word) => address.includes(word)));
  return isSameName && lineLength([branch.at, place.at]) < SAME_PLACE_METRES;
}

const inReach = ({ metres }: FoundPlace) => metres < FURTHEST_KM * 1000;

function addPlaces(listed: FoundPlace[], more: FoundPlace[], most: number) {
  const places = [...listed];
  for (const place of more) {
    const isListed = places.some(
      ({ name, at }) =>
        plainName(name) === plainName(place.name) &&
        lineLength([at, place.at]) < SAME_PLACE_METRES,
    );
    if (!isListed && places.length < listed.length + most) places.push(place);
  }
  return places;
}

export function readPlaces(
  near: Found[],
  wide: Found[],
  businesses: ListedBusiness[],
  here: LatLon,
): Place[] {
  const mapped = readFound(near, here);
  const others = readFound(wide, here).filter(inReach);
  const extra = readBusinesses(businesses, here).filter(
    (business) =>
      inReach(business) &&
      ![...mapped, ...others].some((place) => isBranchOf(business, place)),
  );
  const closest = nearestFirst([...mapped, ...extra]);
  const listed = addPlaces([], closest, MOST_NEAR);
  const most = Math.max(MOST_WIDE, MOST_NEAR - listed.length);
  return nearestFirst(addPlaces(listed, others, most));
}

export function routeUrl(from: LatLon, to: LatLon, sport: Sport) {
  const [folder, profile] =
    sport === "bike" ? ["routed-bike", "bike"] : ["routed-foot", "foot"];
  const ends = [from, to]
    .map(({ lat, lon }) => `${lon.toFixed(6)},${lat.toFixed(6)}`)
    .join(";");
  return `${ROUTER}/${folder}/route/v1/${profile}/${ends}?overview=full&geometries=geojson`;
}

export type RouteAnswer = {
  code: string;
  routes?: { geometry: { coordinates: [number, number][] } }[];
};

export function readRoute({ code, routes }: RouteAnswer): LatLon[] {
  const line = routes?.[0]?.geometry.coordinates;
  if (code !== "Ok" || !line)
    throw new Error("There's no way there that the map knows of.");
  const points = line.map(([lon, lat]) => ({ lat, lon }));
  if (lineLength(points) < SHORTEST_METRES)
    throw new Error("You're already there.");
  return points;
}

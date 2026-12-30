import { lineLength, type LatLon } from "./route-pack.js";
import type { Sport } from "./stored-route.js";

export type Place = { name: string; detail: string; at: LatLon };

const SEARCH = "https://nominatim.openstreetmap.org/search";
const ROUTER = "https://routing.openstreetmap.de";
const NEARBY_DEGREES = 0.5;
const SHORTEST_METRES = 30;

export function searchUrl(text: string, { lat, lon }: LatLon) {
  const box = [
    lon - NEARBY_DEGREES,
    lat + NEARBY_DEGREES,
    lon + NEARBY_DEGREES,
    lat - NEARBY_DEGREES,
  ];
  const asked = new URLSearchParams({
    q: text,
    format: "jsonv2",
    limit: "6",
    viewbox: box.map((side) => side.toFixed(2)).join(),
  });
  return `${SEARCH}?${asked}`;
}

type Found = { name?: string; display_name: string; lat: string; lon: string };

export function readPlaces(found: Found[], here: LatLon): Place[] {
  return found.map(({ name, display_name, lat, lon }) => {
    const at = { lat: Number(lat), lon: Number(lon) };
    const parts = display_name.split(", ");
    const title = name || parts.slice(0, 2).join(" ");
    const area = parts.slice(name ? 1 : 2, name ? 4 : 5).join(", ");
    const away = `${(lineLength([here, at]) / 1000).toFixed(1)} km away`;
    return { name: title, detail: area ? `${away}, ${area}` : away, at };
  });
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

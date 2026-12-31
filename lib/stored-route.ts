import type { Relief } from "./relief.js";
import type { Layers, RoutePack } from "./route-pack.js";

export const MAX_STORED_BYTES = 30_000;
const MAX_HEIGHTS = 200;

export function readCode(text: string): string | null {
  const code = text.toUpperCase().replace(/[^A-Z0-9]/g, "");
  return /^[A-HJ-NP-Z2-9]{8}$/.test(code) ? code : null;
}

const isNumbers = (value: unknown): value is number[] =>
  Array.isArray(value) && value.every(Number.isInteger);
const isLayer = (value: unknown): value is number[][] =>
  Array.isArray(value) &&
  value.every((line) => isNumbers(line) && line.length % 2 === 0);

function readLayers(value: unknown): Layers | null {
  if (typeof value !== "object" || value === null) return null;
  const { roads, paths, streams, water, woods } = value as Record<
    string,
    unknown
  >;
  if (!isLayer(roads) || !isLayer(paths) || !isLayer(streams)) return null;
  if (!isLayer(water) || !isLayer(woods)) return null;
  return { roads, paths, streams, water, woods };
}

function readRelief(value: unknown): Relief | null {
  if (typeof value !== "object" || value === null) return null;
  const {
    contours,
    mainContours,
    cliffs,
    places = [],
  } = value as Record<string, unknown>;
  if (!isLayer(contours) || !isLayer(mainContours) || !isLayer(cliffs))
    return null;
  if (!isNumbers(places) || places.length % 3) return null;
  return { contours, mainContours, cliffs, places };
}

export function readStoredRoute(value: unknown): RoutePack | null {
  if (typeof value !== "object" || value === null) return null;
  const {
    name,
    origin,
    route,
    turns,
    heights = [],
    far,
    relief,
  } = value as Record<string, unknown>;
  if (typeof name !== "string" || !name || name.length > 40) return null;
  if (!isNumbers(origin) || origin.length !== 2) return null;
  if (!isNumbers(route) || route.length < 4 || route.length % 2) return null;
  if (!isNumbers(turns) || turns.length % 3) return null;
  if (!isNumbers(heights) || heights.length > MAX_HEIGHTS) return null;
  const layers = readLayers(value);
  const checkedFar = far === undefined ? undefined : readLayers(far);
  const checkedRelief = relief === undefined ? undefined : readRelief(relief);
  if (!layers || checkedFar === null || checkedRelief === null) return null;
  return {
    name,
    origin: [origin[0], origin[1]],
    route,
    turns,
    heights,
    ...layers,
    ...(checkedFar && { far: checkedFar }),
    ...(checkedRelief && { relief: checkedRelief }),
  };
}

export const SPORTS = ["walk", "hike", "run", "bike", "mountaineer"] as const;
export type Sport = (typeof SPORTS)[number];

export function readSport(value: unknown): Sport | null {
  if (typeof value !== "object" || value === null || !("sport" in value))
    return null;
  return SPORTS.find((sport) => sport === value.sport) ?? null;
}

export type RouteSummary = {
  id: string;
  name: string;
  metres: number;
  sent: number;
  loaded: boolean;
  removing: boolean;
  live: boolean;
  start?: "waiting" | "sent";
  shape: string;
};

export function readRouteIds(value: unknown): string[] | null {
  if (typeof value !== "object" || value === null || !("on" in value))
    return null;
  const ids = value.on;
  const isIds = Array.isArray(ids) && ids.every((id) => typeof id === "string");
  return isIds ? ids : null;
}

export const canMountaineer = (watch: unknown) =>
  typeof watch === "object" &&
  watch !== null &&
  "mountaineer" in watch &&
  watch.mountaineer === true;

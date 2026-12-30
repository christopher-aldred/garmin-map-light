import { makeMapStore, type Box } from "../lib/map-cells.js";
import { patientFetch } from "../lib/patient-fetch.js";

async function loadBox({ west, south, east, north }: Box) {
  const box = [west, south, east, north].map((side) => side.toFixed(5));
  const response = await patientFetch(
    `https://api.openstreetmap.org/api/0.6/map.json?bbox=${box}`,
  );
  if (response.status === 400) return "too big" as const;
  if (!response.ok)
    throw new Error("OpenStreetMap isn't answering. Try again in a minute.");
  return (await response.json()).elements;
}

export const cachedMap = makeMapStore(loadBox);

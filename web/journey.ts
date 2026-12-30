import {
  readPlaces,
  readRoute,
  routeUrl,
  searchUrl,
  type Place,
  type RouteAnswer,
} from "../lib/journey.js";
import type { LatLon } from "../lib/route-pack.js";
import { SPORTS, type Sport } from "../lib/stored-route.js";

export function findMe(): Promise<LatLon> {
  return new Promise((resolve, reject) =>
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => resolve({ lat: coords.latitude, lon: coords.longitude }),
      () => reject(new Error("Can't find you. Allow location and try again.")),
      { enableHighAccuracy: true, timeout: 15_000, maximumAge: 30_000 },
    ),
  );
}

export async function searchPlaces(
  text: string,
  here: LatLon,
): Promise<Place[]> {
  const response = await fetch(searchUrl(text, here)).catch(() => null);
  if (!response?.ok) throw new Error("The search isn't answering. Try again.");
  const places = readPlaces(await response.json(), here);
  if (!places.length) throw new Error(`Nothing found for "${text}".`);
  return places;
}

export async function planRoute(from: LatLon, to: LatLon, sport: Sport) {
  const response = await fetch(routeUrl(from, to, sport)).catch(() => null);
  const answer: RouteAnswer | null = await response?.json().catch(() => null);
  if (!answer) throw new Error("The route planner isn't answering. Try again.");
  return readRoute(answer);
}

export function askSport(name: string): Promise<Sport | null> {
  const dialog = document.querySelector<HTMLDialogElement>("#start");
  if (!dialog) return Promise.resolve(null);
  const title = dialog.querySelector("h2");
  if (title) title.textContent = name;
  dialog.returnValue = "";
  for (const button of dialog.querySelectorAll("button"))
    button.onclick = () => dialog.close(button.value);
  dialog.showModal();
  return new Promise((resolve) =>
    dialog.addEventListener(
      "close",
      () =>
        resolve(SPORTS.find((sport) => sport === dialog.returnValue) ?? null),
      { once: true },
    ),
  );
}

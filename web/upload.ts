import { cachedMap } from "./osm.js";
import { metresClimbed } from "../lib/heights.js";
import { loadHeights, loadRelief } from "./terrain.js";
import { clearDrawing, drawRoute } from "./draw.js";
import { setUpWelcome } from "./welcome.js";
import {
  lineLength,
  makeRoutePack,
  MARGIN,
  readGpx,
  routeName,
  type LatLon,
} from "../lib/route-pack.js";
import { readCode, type RouteSummary } from "../lib/stored-route.js";

const CODE_KEY = "watch-code";
const REFRESH_MILLIS = 10_000;
const find = <T extends Element = HTMLElement>(selector: string) => {
  const element = document.querySelector<T>(selector);
  if (!element) throw new Error(`The page has no ${selector}`);
  return element;
};
const gpxForm = find<HTMLFormElement>("#gpx");
const drawnForm = find<HTMLFormElement>("#drawn");
const fileInput = find<HTMLInputElement>("#file");
const nameInput = find<HTMLInputElement>("#name");
const drawButton = find<HTMLButtonElement>("#draw");
const aside = find("aside");
const section = find("section");
const list = find("ul");

let code: string | null = null;
let drawn: LatLon[] = [];
let shown = "";
const say = (text: string) => {
  find("#status").textContent = text;
};

function whereIs({ loaded, removing }: RouteSummary) {
  if (removing) return "leaves your watch when you next open Map Nav";
  return loaded ? "on your watch" : "not on your watch";
}

function describe(route: RouteSummary) {
  const { metres, sent } = route;
  const length = `${(metres / 1000).toFixed(1)} km`;
  const day = new Date(sent).toLocaleDateString(undefined, {
    day: "numeric",
    month: "short",
  });
  return `${length}, sent ${day}, ${whereIs(route)}`;
}

function routeItem(route: RouteSummary) {
  const item = document.createElement("li");
  const text = document.createElement("div");
  const name = document.createElement("strong");
  const detail = document.createElement("span");
  const remove = document.createElement("button");
  name.textContent = route.name;
  detail.textContent = describe(route);
  remove.textContent = "Remove";
  remove.hidden = route.removing;
  remove.ariaLabel = `Remove ${route.name}`;
  remove.addEventListener("click", async () => {
    remove.disabled = true;
    const response = await fetch(`/api/routes/${code}/${route.id}`, {
      method: "DELETE",
    }).catch(() => null);
    remove.disabled = !!response?.ok;
    if (!response?.ok)
      return say("That didn't work. Check your connection and try again.");
    const { onWatch } = await response.json();
    say(
      onWatch
        ? `Open Map Nav on your watch, near your phone, to finish removing ${route.name}.`
        : `${route.name} removed.`,
    );
    await showRoutes();
  });
  text.append(name, detail);
  item.append(text, remove);
  return item;
}

async function showRoutes() {
  const asked = code;
  if (!asked) return;
  const response = await fetch(`/api/routes/${asked}`).catch(() => null);
  if (!response?.ok) return;
  const { routes }: { routes: RouteSummary[] } = await response.json();
  const found = JSON.stringify(routes);
  if (asked !== code || found === shown) return;
  shown = found;
  section.hidden = !routes.length;
  list.replaceChildren(...routes.map(routeItem));
}

async function send(name: string, points: LatLon[]) {
  say("Getting the map…");
  const [elements, heights] = await Promise.all([
    cachedMap(points, MARGIN),
    loadHeights(points),
  ]);
  const pack = makeRoutePack(
    name.slice(0, 40) || "Route",
    points,
    elements,
    heights,
  );
  const relief = await loadRelief(points, elements);
  say("Sending…");
  const response = await fetch(`/api/routes/${code}`, {
    method: "POST",
    body: JSON.stringify({ ...pack, relief }),
  });
  if (!response.ok) throw new Error((await response.json()).error);
  await showRoutes();
  const turns = pack.turns.length / 3;
  const climb = heights.length
    ? ` and ${metresClimbed(heights)} m of climbing.`
    : ". The heights didn't load, so it has no elevation profile.";
  say(
    `${pack.name} is ready, with ${turns} ${turns === 1 ? "turn" : "turns"}${climb} It loads by itself while your watch shows the QR code.`,
  );
}

async function sendFrom(form: HTMLFormElement, work: () => Promise<void>) {
  const button = form.querySelector("button");
  const status = find("#status");
  if (button) button.disabled = true;
  status.ariaBusy = "true";
  try {
    await work();
  } catch (error) {
    say(error instanceof Error ? error.message : "Something went wrong.");
  } finally {
    status.ariaBusy = "false";
    if (button) button.disabled = false;
  }
}

function showDrawn() {
  drawnForm.hidden = !drawn.length;
  drawButton.hidden = !!drawn.length;
  find("#length").textContent = `${(lineLength(drawn) / 1000).toFixed(1)} km`;
}

async function draw() {
  const route = await drawRoute();
  if (!route) return;
  drawn = route;
  if (!nameInput.value) {
    const day = new Date().toLocaleDateString(undefined, {
      day: "numeric",
      month: "short",
    });
    nameInput.value = `Walk ${day}`;
  }
  say("");
  showDrawn();
}

function findWatch() {
  const scanned = readCode(location.hash);
  if (scanned) localStorage.setItem(CODE_KEY, scanned);
  code = localStorage.getItem(CODE_KEY);
  find("#scan").hidden = !!code;
  find("#send").hidden = !code;
  section.hidden = true;
  shown = "";
  void showRoutes();
}

async function takeSharedFile() {
  const shared = new URLSearchParams(location.search).get("shared");
  if (!shared) return;
  history.replaceState(null, "", "/");
  if (!code) return say("Scan the QR code first, then share the file again.");
  const cache = await caches.open("shared");
  const saved = await cache.match("/shared-route");
  if (shared !== "file" || !saved)
    return say("The file didn't arrive. Share it again, or choose it here.");
  await cache.delete("/shared-route");
  const name = decodeURIComponent(saved.headers.get("X-File-Name") ?? "");
  const files = new DataTransfer();
  files.items.add(new File([await saved.blob()], name || "route.gpx"));
  fileInput.files = files.files;
  say(`${name} is chosen. Tap Send route.`);
}

function refresh() {
  if (document.visibilityState === "visible") void showRoutes();
}

type InstallEvent = Event & { prompt: () => Promise<{ outcome: string }> };

function offerInstall(event: Event) {
  if (!/Android/.test(navigator.userAgent)) return;
  event.preventDefault();
  aside.hidden = false;
  const install = aside.querySelector("button");
  if (install)
    install.onclick = async () => {
      aside.hidden = true;
      await (event as InstallEvent).prompt();
    };
}

window.addEventListener("beforeinstallprompt", offerInstall);
window.addEventListener("hashchange", findWatch);
document.addEventListener("visibilitychange", refresh);
setInterval(refresh, REFRESH_MILLIS);
void navigator.serviceWorker?.register("/sw.js");
findWatch();
void takeSharedFile();
setUpWelcome(find<HTMLDialogElement>("#welcome"), find("#how"));

drawButton.addEventListener("click", draw);
find("#edit").addEventListener("click", draw);

gpxForm.addEventListener("submit", (event) => {
  event.preventDefault();
  const file = fileInput.files?.[0];
  if (!file) return;
  void sendFrom(gpxForm, async () => {
    say("Reading the route…");
    const xml = await file.text();
    const name = routeName(xml) ?? file.name.replace(/\.gpx$/i, "");
    await send(name, readGpx(xml));
    gpxForm.reset();
  });
});

drawnForm.addEventListener("submit", (event) => {
  event.preventDefault();
  void sendFrom(drawnForm, async () => {
    await send(nameInput.value.trim(), drawn);
    drawn = [];
    clearDrawing();
    drawnForm.reset();
    showDrawn();
  });
});

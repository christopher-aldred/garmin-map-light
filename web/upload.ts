import { moveToRoads } from "../lib/snap.js";
import { cachedMap } from "./osm.js";
import { metresClimbed } from "../lib/heights.js";
import { loadHeights, loadRelief } from "./terrain.js";
import { clearDrawing, drawRoute } from "./draw.js";
import { askWhatToDo, findMe, planRoute, searchPlaces } from "./journey.js";
import { showStep, whileLoading } from "./loading.js";
import { setUpWelcome } from "./welcome.js";
import type { Place } from "../lib/journey.js";
import {
  lineLength,
  makeRoutePack,
  FAR_MARGIN,
  MARGIN,
  readGpx,
  routeName,
  type LatLon,
} from "../lib/route-pack.js";
import { SHAPE_SIZE } from "../lib/route-shape.js";
import {
  readCode,
  type RouteSummary,
  type Sport,
} from "../lib/stored-route.js";

const CODE_KEY = "watch-code";
const MOUNTAINEER_KEY = "mountaineer-watch";
const REFRESH_MILLIS = 10_000;
const find = <T extends Element = HTMLElement>(selector: string) => {
  const element = document.querySelector<T>(selector);
  if (!element) throw new Error(`The page has no ${selector}`);
  return element;
};
const saveSheet = find<HTMLDialogElement>("#save");
const drawnForm = find<HTMLFormElement>("#drawn");
const nameInput = find<HTMLInputElement>("#name");
const drawButton = find<HTMLButtonElement>("#draw");
const fileInput = find<HTMLInputElement>("#file");
const installOffer = find("aside");
const savedRoutes = find("#saved");
const list = find("#routes");
const goForm = find<HTMLFormElement>("#go");
const placeInput = find<HTMLInputElement>("#place");
const foundList = find("#found");

let code: string | null = null;
let drawn: LatLon[] = [];
let shown = "";
const say = (text: string) => {
  find("#status").textContent = text;
};

function whereIs({ loaded, removing, start }: RouteSummary) {
  if (start === "waiting") return "starts when you open Map Nav";
  if (start === "sent") return "started on your watch";
  if (removing) return "leaves your watch when you open Map Nav";
  return loaded ? "on your watch" : "not on your watch yet";
}

const inKilometres = (metres: number) => `${(metres / 1000).toFixed(1)} km`;

function drawShape(points: string) {
  const make = (tag: string) =>
    document.createElementNS("http://www.w3.org/2000/svg", tag);
  const picture = make("svg");
  const line = make("polyline");
  picture.setAttribute("viewBox", `0 0 ${SHAPE_SIZE} ${SHAPE_SIZE}`);
  picture.setAttribute("class", "shape");
  picture.setAttribute("aria-hidden", "true");
  line.setAttribute("points", points);
  picture.append(line);
  return picture;
}

function listItem(title: string, about: string, canStart = true) {
  const item = document.createElement("li");
  const button = document.createElement("button");
  const text = document.createElement("span");
  const name = document.createElement("strong");
  const detail = document.createElement("small");
  const start = document.createElement("em");
  button.className = "item";
  button.disabled = !canStart;
  name.textContent = title;
  detail.textContent = about;
  start.textContent = canStart ? "Start" : "";
  text.append(name, detail);
  button.append(text, start);
  item.append(button);
  return { item, button };
}

async function startOnWatch(id: string, name: string, sport: Sport) {
  const response = await fetch(`/api/routes/${code}/${id}`, {
    method: "POST",
    body: JSON.stringify({ sport }),
  });
  if (!response.ok) throw new Error((await response.json()).error);
  await showRoutes();
  say(
    `Open Map Nav on your watch, near your phone. ${name} starts by itself within about 5 seconds.`,
  );
}

async function goTo({ name, at }: Place, here: LatLon, sport: Sport) {
  await showStep("Finding the way…");
  const points = await planRoute(here, at, sport);
  const { id } = await send(name, points, true);
  foundList.replaceChildren();
  goForm.reset();
  await startOnWatch(id, name, sport);
}

function placeItem(place: Place, here: LatLon) {
  const { name, detail } = place;
  const { item, button } = listItem(name, detail);
  button.addEventListener("click", async () => {
    const choice = await askWhatToDo(name, detail, false);
    if (choice && choice !== "remove")
      await load(() => goTo(place, here, choice));
  });
  return item;
}

async function removeRoute({ id, name }: RouteSummary) {
  const response = await fetch(`/api/routes/${code}/${id}`, {
    method: "DELETE",
  }).catch(() => null);
  if (!response?.ok)
    throw new Error("That didn't work. Check your connection and try again.");
  const { onWatch } = await response.json();
  await showRoutes();
  say(
    onWatch
      ? `Open Map Nav on your watch, near your phone, to finish removing ${name}.`
      : `${name} removed.`,
  );
}

function routeItem(route: RouteSummary) {
  const { id, name, metres, sent, removing, shape } = route;
  const length = inKilometres(metres);
  const { item, button } = listItem(
    name,
    `${length}, ${whereIs(route)}`,
    !removing,
  );
  const day = new Date(sent).toLocaleDateString(undefined, {
    day: "numeric",
    month: "short",
  });
  button.prepend(drawShape(shape));
  button.addEventListener("click", async () => {
    const choice = await askWhatToDo(name, `${length}, sent ${day}`, true);
    if (choice)
      await showWork(button, () =>
        choice === "remove"
          ? removeRoute(route)
          : startOnWatch(id, name, choice),
      );
  });
  return item;
}

type Listed = { routes: RouteSummary[]; mountaineer: boolean };

async function showRoutes() {
  const asked = code;
  if (!asked) return;
  const response = await fetch(`/api/routes/${asked}`).catch(() => null);
  if (!response?.ok) return;
  const { routes, mountaineer }: Listed = await response.json();
  if (mountaineer) localStorage.setItem(MOUNTAINEER_KEY, asked);
  find("#mountaineer").hidden = localStorage.getItem(MOUNTAINEER_KEY) !== asked;
  const found = JSON.stringify(routes);
  if (asked !== code || found === shown) return;
  shown = found;
  savedRoutes.hidden = !routes.length;
  list.replaceChildren(...routes.map(routeItem));
}

async function send(name: string, points: LatLon[], live = false) {
  await showStep("Getting the map…");
  const [elements, heights] = await Promise.all([
    cachedMap(points, FAR_MARGIN, MARGIN),
    loadHeights(points),
  ]);
  await showStep("Drawing your map…");
  const line = live ? moveToRoads(points, elements) : points;
  const pack = makeRoutePack(
    name.slice(0, 40) || "Route",
    line,
    elements,
    heights,
  );
  const relief = await loadRelief(line, elements);
  await showStep("Sending…");
  const response = await fetch(`/api/routes/${code}${live ? "?live" : ""}`, {
    method: "POST",
    body: JSON.stringify({ ...pack, relief }),
  });
  const { id, error } = await response.json();
  if (!response.ok) throw new Error(error);
  await showRoutes();
  const turns = pack.turns.length / 3;
  const climb = heights.length
    ? ` and ${metresClimbed(heights)} m of climbing.`
    : ". The heights didn't load, so it has no elevation profile.";
  const ready = `${pack.name} is ready, with ${turns} ${turns === 1 ? "turn" : "turns"}${climb} Open Map Nav on your watch and it loads by itself.`;
  return { id: String(id), ready };
}

const problemWith = (error: unknown) =>
  error instanceof Error ? error.message : "Something went wrong.";

const sayWhatFailed = (error: unknown) => say(problemWith(error));

async function showWork(button: HTMLButtonElement, work: () => Promise<void>) {
  const status = find("#status");
  button.disabled = true;
  status.ariaBusy = "true";
  try {
    await work();
  } catch (error) {
    sayWhatFailed(error);
  } finally {
    status.ariaBusy = "false";
    button.disabled = false;
  }
}

async function load(work: () => Promise<void>) {
  say("");
  try {
    await whileLoading(work);
  } catch (error) {
    sayWhatFailed(error);
  }
}

async function draw() {
  saveSheet.close();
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
  find("#length").textContent = inKilometres(lineLength(drawn));
  say("");
  saveSheet.showModal();
}

async function sendFile(file: File) {
  await showStep("Reading the route…");
  const xml = await file.text();
  const name = routeName(xml) ?? file.name.replace(/\.gpx$/i, "");
  say((await send(name, readGpx(xml))).ready);
}

function findWatch() {
  const scanned = readCode(location.hash);
  if (scanned) localStorage.setItem(CODE_KEY, scanned);
  code = localStorage.getItem(CODE_KEY);
  find("#scan").hidden = !!code;
  find("#send").hidden = !code;
  savedRoutes.hidden = true;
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
    return say("The file didn't arrive. Share it again, or open it here.");
  await cache.delete("/shared-route");
  const name = decodeURIComponent(saved.headers.get("X-File-Name") ?? "");
  const file = new File([await saved.blob()], name || "route.gpx");
  await load(() => sendFile(file));
}

function refresh() {
  if (document.visibilityState === "visible") void showRoutes();
}

type InstallEvent = Event & { prompt: () => Promise<{ outcome: string }> };

function offerInstall(event: Event) {
  if (!/Android/.test(navigator.userAgent)) return;
  event.preventDefault();
  installOffer.hidden = false;
  const install = installOffer.querySelector("button");
  if (install)
    install.onclick = async () => {
      installOffer.hidden = true;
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

find("#notice button").addEventListener("click", () => say(""));
placeInput.addEventListener("input", () => {
  find("#progress").textContent = "";
  if (!placeInput.value) foundList.replaceChildren();
});

async function search() {
  const button = find<HTMLButtonElement>("#go button");
  const progress = find("#progress");
  say("");
  foundList.replaceChildren();
  button.disabled = true;
  button.ariaBusy = "true";
  try {
    progress.textContent = "Finding you…";
    const here = await findMe();
    progress.textContent = "Searching…";
    const places = await searchPlaces(placeInput.value.trim(), here);
    foundList.replaceChildren(...places.map((place) => placeItem(place, here)));
    progress.textContent = "";
  } catch (error) {
    progress.textContent = problemWith(error);
  } finally {
    button.ariaBusy = "false";
    button.disabled = false;
  }
}

goForm.addEventListener("submit", (event) => {
  event.preventDefault();
  placeInput.blur();
  void search();
});

fileInput.addEventListener("change", async () => {
  const file = fileInput.files?.[0];
  if (file) await load(() => sendFile(file));
  fileInput.value = "";
});

drawnForm.addEventListener("submit", () => {
  void load(async () => {
    say((await send(nameInput.value.trim(), drawn)).ready);
    clearDrawing();
    drawnForm.reset();
  });
});

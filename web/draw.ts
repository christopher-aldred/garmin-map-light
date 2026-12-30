import type { LayerGroup, Map as LeafletMap, Polyline } from "leaflet";
import { lineLength, type LatLon } from "../lib/route-pack.js";
import { fingerSlack, snapToPaths } from "../lib/snap.js";
import { nextPaint } from "./loading.js";
import { cachedMap } from "./osm.js";

type Leaflet = typeof import("leaflet");
type Place = { lat: number; lng: number; zoom: number };

const LEAFLET = "https://unpkg.com/leaflet@1.9.4/dist/leaflet";
const SCRIPT_HASH = "sha256-20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo=";
const STYLE_HASH = "sha256-p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY=";
const PLACE_KEY = "map-place";
const FIRST_PLACE: Place = { lat: 54.5, lng: -3, zoom: 5 };
const WALK_ZOOM = 16;
const MIN_DRAW_ZOOM = 11;
const STREET_ZOOM = 13;
const MIN_STROKE_PIXELS = 20;
const MAP_MARGIN = 100;
const ROUTE_STYLE = { color: "#c2185b", weight: 6, opacity: 0.85 };
const PEN_STYLE = { color: "#c2185b", weight: 4, dashArray: "4 8" };

const part = <T extends HTMLElement = HTMLButtonElement>(id: string) =>
  document.getElementById(id) as T;
const advise = (text: string) => {
  part("advice").textContent = text;
};

function loadTag(tag: HTMLScriptElement | HTMLLinkElement, hash: string) {
  tag.integrity = hash;
  tag.crossOrigin = "anonymous";
  return new Promise<void>((resolve, reject) => {
    tag.onload = () => resolve();
    tag.onerror = () => {
      tag.remove();
      reject(new Error("The map didn't load. Check your connection."));
    };
    document.head.append(tag);
  });
}

async function loadLeaflet(): Promise<Leaflet> {
  const page = window as unknown as { L?: Leaflet };
  if (!page.L) {
    const style = document.createElement("link");
    style.rel = "stylesheet";
    style.href = `${LEAFLET}.css`;
    const script = document.createElement("script");
    script.src = `${LEAFLET}.js`;
    await Promise.all([
      loadTag(style, STYLE_HASH),
      loadTag(script, SCRIPT_HASH),
    ]);
  }
  if (!page.L) throw new Error("The map didn't load.");
  return page.L;
}

function savedPlace(): Place {
  const saved = localStorage.getItem(PLACE_KEY);
  return saved ? JSON.parse(saved) : FIRST_PLACE;
}

class Drawing {
  private strokes: LatLon[][] = [];
  private pen: Polyline | null = null;
  private drawing = false;
  private busy = false;
  private readonly fingers = new Set<number>();
  private readonly routeLayer: LayerGroup;
  private readonly here: LayerGroup;

  constructor(
    private readonly leaflet: Leaflet,
    private readonly map: LeafletMap,
  ) {
    this.routeLayer = leaflet.layerGroup().addTo(map);
    this.here = leaflet.layerGroup().addTo(map);
    const area = map.getContainer();
    area.addEventListener("pointerdown", (event) => this.penDown(event));
    area.addEventListener("pointermove", (event) => this.penMove(event));
    area.addEventListener("pointerup", (event) => void this.penUp(event));
    area.addEventListener("pointercancel", (event) => {
      this.fingers.delete(event.pointerId);
      this.dropPen();
    });
    map.on("moveend", () => {
      const { lat, lng } = map.getCenter();
      const place: Place = { lat, lng, zoom: map.getZoom() };
      localStorage.setItem(PLACE_KEY, JSON.stringify(place));
    });
    map.on("zoomend", () => this.advise());
    part("move").onclick = () => this.setDrawing(false);
    part("pen").onclick = () => this.setDrawing(true);
    part("undo").onclick = () => {
      this.strokes.pop();
      this.show();
    };
    part("locate").onclick = () => this.locate();
    this.setDrawing(false);
    this.show();
  }

  get route(): LatLon[] {
    return this.strokes.flatMap((stroke, i) => (i ? stroke.slice(1) : stroke));
  }

  clear() {
    this.strokes = [];
    this.show();
  }

  resize() {
    this.map.invalidateSize();
  }

  locate() {
    advise("Finding you…");
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => {
        const at: [number, number] = [coords.latitude, coords.longitude];
        this.map.setView(at, Math.max(this.map.getZoom(), WALK_ZOOM));
        this.here.clearLayers();
        this.leaflet
          .circleMarker(at, {
            radius: 8,
            color: "#fff",
            weight: 3,
            fillColor: "#1a73e8",
            fillOpacity: 1,
          })
          .addTo(this.here);
        this.advise();
      },
      () => advise("Can't find you. Move the map to where you'll start."),
      { enableHighAccuracy: true, timeout: 10_000, maximumAge: 60_000 },
    );
  }

  private setDrawing(drawing: boolean) {
    this.drawing = drawing;
    this.map.dragging[drawing ? "disable" : "enable"]();
    this.map.doubleClickZoom[drawing ? "disable" : "enable"]();
    this.map.getContainer().classList.toggle("drawing", drawing);
    part("pen").ariaPressed = String(drawing);
    part("move").ariaPressed = String(!drawing);
    this.advise();
  }

  private advise() {
    const metres = lineLength(this.route);
    const length = metres ? `${(metres / 1000).toFixed(1)} km. ` : "";
    if (!this.drawing)
      advise(`${length}Move the map to where you want to draw, then tap Draw.`);
    else if (this.map.getZoom() < MIN_DRAW_ZOOM)
      advise(`${length}Zoom in to draw.`);
    else if (this.map.getZoom() < STREET_ZOOM)
      advise(`${length}Draw along the paths. In towns, zoom in first.`);
    else if (metres)
      advise(`${length}Keep drawing from the end, or tap Use route.`);
    else advise("Draw along the paths with one finger. Use two to zoom.");
  }

  private penDown(event: PointerEvent) {
    this.fingers.add(event.pointerId);
    const onControl = (event.target as Element).closest(".leaflet-control");
    if (this.fingers.size > 1 || onControl) return this.dropPen();
    if (!this.drawing || this.busy || this.map.getZoom() < MIN_DRAW_ZOOM)
      return;
    this.pen = this.leaflet
      .polyline([this.map.mouseEventToLatLng(event)], PEN_STYLE)
      .addTo(this.map);
  }

  private penMove(event: PointerEvent) {
    this.pen?.addLatLng(this.map.mouseEventToLatLng(event));
  }

  private dropPen() {
    this.pen?.remove();
    this.pen = null;
  }

  private async penUp(event: PointerEvent) {
    this.fingers.delete(event.pointerId);
    const pen = this.pen;
    this.pen = null;
    if (!pen) return;
    const drawn = (pen.getLatLngs() as { lat: number; lng: number }[]).map(
      ({ lat, lng }) => ({ lat, lon: lng }),
    );
    const metresPerPixel = this.metresPerPixel();
    if (lineLength(drawn) < metresPerPixel * MIN_STROKE_PIXELS) {
      pen.remove();
      return;
    }
    const end = this.route.at(-1);
    this.setBusy(true);
    advise("Following the paths…");
    try {
      await nextPaint();
      const line = end ? [end, ...drawn] : drawn;
      const elements = await cachedMap(line, MAP_MARGIN);
      const snapped = snapToPaths(line, elements, fingerSlack(metresPerPixel));
      this.strokes.push(end ? [end, ...snapped] : snapped);
      this.show();
    } catch (error) {
      advise(error instanceof Error ? error.message : "Something went wrong.");
    } finally {
      this.setBusy(false);
      pen.remove();
    }
  }

  private setBusy(busy: boolean) {
    this.busy = busy;
    this.map.getContainer().ariaBusy = String(busy);
    for (const button of ["use", "undo"])
      part(button).disabled = busy || !this.strokes.length;
  }

  private metresPerPixel() {
    const middle = this.map.getSize().divideBy(2);
    const across = this.leaflet.point(middle.x + 100, middle.y);
    const from = this.map.containerPointToLatLng(middle);
    return from.distanceTo(this.map.containerPointToLatLng(across)) / 100;
  }

  private show() {
    this.routeLayer.clearLayers();
    const line = this.route.map(({ lat, lon }): [number, number] => [lat, lon]);
    part("undo").disabled = !line.length;
    part("use").disabled = !line.length;
    if (line.length) {
      this.leaflet.polyline(line, ROUTE_STYLE).addTo(this.routeLayer);
      const ends: [[number, number], string][] = [
        [line[0], "#1f6b3a"],
        [line[line.length - 1], "#c2185b"],
      ];
      for (const [at, fillColor] of ends)
        this.leaflet
          .circleMarker(at, {
            radius: 7,
            color: "#fff",
            weight: 3,
            fillColor,
            fillOpacity: 1,
          })
          .addTo(this.routeLayer);
    }
    this.advise();
  }
}

let current: Drawing | null = null;

async function startDrawing(): Promise<Drawing> {
  const leaflet = await loadLeaflet();
  const { lat, lng, zoom } = savedPlace();
  const map = leaflet.map("map", { zoomSnap: 0.5 }).setView([lat, lng], zoom);
  leaflet
    .tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 19,
      attribution:
        '© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
    })
    .addTo(map);
  const drawing = new Drawing(leaflet, map);
  drawing.locate();
  return drawing;
}

export const clearDrawing = () => current?.clear();

export async function drawRoute(): Promise<LatLon[] | null> {
  const dialog = document.querySelector<HTMLDialogElement>("#drawing");
  if (!dialog) return null;
  dialog.returnValue = "";
  dialog.showModal();
  part("cancel").onclick = () => dialog.close();
  part("use").onclick = () => dialog.close("use");
  const closed = new Promise<string>((resolve) =>
    dialog.addEventListener("close", () => resolve(dialog.returnValue), {
      once: true,
    }),
  );
  current?.resize();
  if (!current) {
    advise("Loading the map…");
    try {
      current = await startDrawing();
    } catch (error) {
      advise(error instanceof Error ? error.message : "The map didn't load.");
    }
  }
  return (await closed) === "use" ? (current?.route ?? null) : null;
}

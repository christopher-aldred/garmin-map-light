import { routeHeights, type LoadTile } from "../lib/heights.js";
import { makeRelief } from "../lib/relief.js";
import type { LatLon, OsmElement } from "../lib/route-pack.js";

const TILES = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium";

async function fetchTile(zoom: number, x: number, y: number) {
  const response = await fetch(`${TILES}/${zoom}/${x}/${y}.png`);
  if (!response.ok) throw new Error("The heights didn't load.");
  const image = await createImageBitmap(await response.blob(), {
    colorSpaceConversion: "none",
    premultiplyAlpha: "none",
  });
  const canvas = document.createElement("canvas");
  canvas.width = image.width;
  canvas.height = image.height;
  const context = canvas.getContext("2d", { willReadFrequently: true });
  if (!context) throw new Error("The heights didn't load.");
  context.drawImage(image, 0, 0);
  return context.getImageData(0, 0, image.width, image.height).data;
}

const tiles = new Map<string, ReturnType<typeof fetchTile>>();
const loadTile: LoadTile = (...tile) => {
  const key = tile.join("/");
  const loading = tiles.get(key) ?? fetchTile(...tile);
  tiles.set(key, loading);
  loading.catch(() => tiles.delete(key));
  return loading;
};

export const loadHeights = (points: LatLon[]) =>
  routeHeights(points, loadTile).catch((): number[] => []);

export const loadRelief = (points: LatLon[], elements: OsmElement[]) =>
  makeRelief(points, elements, loadTile).catch(() => undefined);

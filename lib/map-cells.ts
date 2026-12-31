import type { LatLon, OsmElement } from "./route-pack.js";

export type Box = { west: number; south: number; east: number; north: number };
export type LoadBox = (box: Box) => Promise<OsmElement[] | "too big">;

const CELL_LAT = 0.02;
const CELL_LON = 0.03;
const METRES_PER_DEGREE = 111195;
const STEP_METRES = 200;
const MAX_CELLS = 48;
const LOADS_AT_ONCE = 4;
const MAX_SPLITS = 3;

export function cellsAround(points: LatLon[], margins: number[]): Box[] {
  const [margin, ...narrower] = margins;
  const cells = new Map<string, Box>();
  const latMargin = margin / METRES_PER_DEGREE;
  const lonMargin = latMargin / Math.cos((points[0].lat * Math.PI) / 180);
  const add = ({ lat, lon }: LatLon) => {
    const lastRow = Math.floor((lat + latMargin) / CELL_LAT);
    const lastColumn = Math.floor((lon + lonMargin) / CELL_LON);
    for (
      let row = Math.floor((lat - latMargin) / CELL_LAT);
      row <= lastRow;
      row++
    )
      for (
        let column = Math.floor((lon - lonMargin) / CELL_LON);
        column <= lastColumn;
        column++
      )
        cells.set(`${row},${column}`, {
          west: column * CELL_LON,
          south: row * CELL_LAT,
          east: (column + 1) * CELL_LON,
          north: (row + 1) * CELL_LAT,
        });
  };
  add(points[0]);
  for (let i = 1; i < points.length; i++) {
    const [from, to] = [points[i - 1], points[i]];
    const degrees = Math.hypot(to.lat - from.lat, to.lon - from.lon);
    const steps = Math.ceil((degrees * METRES_PER_DEGREE) / STEP_METRES);
    for (let step = 1; step <= steps && cells.size <= MAX_CELLS; step++)
      add({
        lat: from.lat + ((to.lat - from.lat) * step) / steps,
        lon: from.lon + ((to.lon - from.lon) * step) / steps,
      });
  }
  if (cells.size > MAX_CELLS && narrower.length)
    return cellsAround(points, narrower);
  if (cells.size > MAX_CELLS)
    throw new Error(
      "This route covers too much ground. Split it into shorter ones.",
    );
  return [...cells.values()];
}

async function loadSplitting(
  load: LoadBox,
  box: Box,
  splits = 0,
): Promise<OsmElement[]> {
  const elements = await load(box);
  if (elements !== "too big") return elements;
  if (splits === MAX_SPLITS)
    throw new Error("The map here is too detailed to load.");
  const lat = (box.south + box.north) / 2;
  const lon = (box.west + box.east) / 2;
  const quarters = [
    { ...box, north: lat, east: lon },
    { ...box, north: lat, west: lon },
    { ...box, south: lat, east: lon },
    { ...box, south: lat, west: lon },
  ];
  const parts: OsmElement[] = [];
  for (const quarter of quarters)
    parts.push(...(await loadSplitting(load, quarter, splits + 1)));
  return parts;
}

export function makeMapStore(load: LoadBox) {
  const loaded = new Map<string, OsmElement[]>();
  return async (
    points: LatLon[],
    ...margins: number[]
  ): Promise<OsmElement[]> => {
    const cells = cellsAround(points, margins).map((box) => ({
      box,
      key: `${box.west},${box.south}`,
    }));
    const missing = cells.filter(({ key }) => !loaded.has(key));
    const loadNext = async (): Promise<void> => {
      const cell = missing.shift();
      if (!cell) return;
      loaded.set(cell.key, await loadSplitting(load, cell.box));
      return loadNext();
    };
    await Promise.all(Array.from({ length: LOADS_AT_ONCE }, loadNext));
    const elements = new Map<string, OsmElement>();
    for (const { key } of cells)
      for (const element of loaded.get(key) ?? [])
        elements.set(`${element.type}${element.id}`, element);
    return [...elements.values()];
  };
}

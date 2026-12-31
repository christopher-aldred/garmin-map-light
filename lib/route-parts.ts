import type { Relief } from "./relief.js";
import type { Layers, RoutePack } from "./route-pack.js";

const MAX_PART_BYTES = 4000;
const BYTES_PER_VALUE = 5;

type FarLayers = { [Name in keyof Layers as `far_${Name}`]: Layers[Name] };
export type RoutePart = Partial<
  Omit<RoutePack, "relief" | "far"> & Relief & FarLayers
>;
export type Extras = { relief: boolean; far: boolean };

const nameFar = (far: Layers): FarLayers => ({
  far_roads: far.roads,
  far_paths: far.paths,
  far_streams: far.streams,
  far_water: far.water,
  far_woods: far.woods,
});

export function splitRoute(pack: RoutePack, wanted: Extras): RoutePart[] {
  const { name, origin, relief, far, ...map } = pack;
  const lists = {
    ...map,
    ...(wanted.relief && relief),
    ...(wanted.far && far && nameFar(far)),
  };
  const parts: RoutePart[] = [{ name, origin }];
  let bytes = 200;
  for (const [key, list] of Object.entries(lists)) {
    let current: (number | number[])[] = [];
    Object.assign(parts[parts.length - 1], { [key]: current });
    for (const item of list) {
      const values = Array.isArray(item) ? item.length + 1 : 1;
      if (bytes + values * BYTES_PER_VALUE > MAX_PART_BYTES) {
        current = [];
        parts.push({ [key]: current });
        bytes = 0;
      }
      current.push(item);
      bytes += values * BYTES_PER_VALUE;
    }
  }
  return parts;
}

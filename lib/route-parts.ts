import type { Relief } from "./relief.js";
import type { RoutePack } from "./route-pack.js";

const MAX_PART_BYTES = 4000;
const BYTES_PER_VALUE = 5;

export type RoutePart = Partial<Omit<RoutePack, "relief"> & Relief>;

export function splitRoute(pack: RoutePack, withRelief: boolean): RoutePart[] {
  const { name, origin, relief, ...map } = pack;
  const lists = withRelief ? { ...map, ...relief } : map;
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

import type { LatLon } from "../lib/route-pack.js";
import type { ListedBusiness } from "../lib/journey.js";
import { makeLimit } from "./limit.js";

const SEARCHES_PER_MINUTE = 30;
const LONGEST_SEARCH = 100;

type Find = (text: string, here: LatLon) => ListedBusiness[];

const readDegrees = (text: string | null, most: number) => {
  const degrees = text ? Number(text) : NaN;
  return Math.abs(degrees) <= most ? degrees : null;
};

export function makeBusinessSearch(find: Find, now = Date.now) {
  const isTooFast = makeLimit(SEARCHES_PER_MINUTE, now);
  const answer = (status: number, body: unknown) =>
    Response.json(body, { status, headers: { "Cache-Control": "no-store" } });

  return (request: Request, caller: string) => {
    if (isTooFast(caller))
      return answer(429, { error: "Too many tries. Wait a minute." });
    const asked = new URL(request.url).searchParams;
    const text = asked.get("q")?.trim() ?? "";
    const lat = readDegrees(asked.get("lat"), 90);
    const lon = readDegrees(asked.get("lon"), 180);
    if (!text || text.length > LONGEST_SEARCH || lat === null || lon === null)
      return answer(400, { error: "That search can't be read." });
    return answer(200, find(text, { lat, lon }));
  };
}

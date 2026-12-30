import type { RoutePack } from "../lib/route-pack.js";
import { splitRoute } from "../lib/route-parts.js";
import {
  MAX_STORED_BYTES,
  readCode,
  readRouteIds,
  readStoredRoute,
  type RouteSummary,
} from "../lib/stored-route.js";

export const MAX_PER_WATCH = 10;
const MAX_ROUTES = 1000;
const MAX_UPLOAD_LETTERS = MAX_STORED_BYTES * 4;
export const REQUESTS_PER_MINUTE = 120;

export type SavedRoute = {
  sent: number;
  loaded: boolean;
  removing?: boolean;
  pack: RoutePack;
};
export type RouteFiles = {
  list: (code: string) => Promise<string[]>;
  read: (code: string, id: string) => Promise<SavedRoute | null>;
  write: (code: string, id: string, route: SavedRoute) => Promise<void>;
  remove: (code: string, id: string) => Promise<void>;
  count: () => Promise<number>;
};

const answer = (status: number, body: unknown) =>
  Response.json(body, { status, headers: { "Cache-Control": "no-store" } });

async function readJson(request: Request): Promise<unknown> {
  return request.json().catch(() => null);
}

function lengthOf(route: number[]) {
  let metres = 0;
  for (let i = 2; i < route.length; i += 2)
    metres += Math.hypot(route[i] - route[i - 2], route[i + 1] - route[i - 1]);
  return Math.round(metres);
}

export function makeRouteApi(files: RouteFiles, now = Date.now) {
  let minute = 0;
  const requests = new Map<string, number>();

  const isTooFast = (caller: string) => {
    const current = Math.floor(now() / 60_000);
    if (current !== minute) requests.clear();
    minute = current;
    const count = (requests.get(caller) ?? 0) + 1;
    requests.set(caller, count);
    return count > REQUESTS_PER_MINUTE;
  };

  async function list(code: string) {
    const routes: RouteSummary[] = [];
    for (const id of await files.list(code)) {
      const saved = await files.read(code, id);
      if (!saved) continue;
      const { sent, loaded, removing = false, pack } = saved;
      const metres = lengthOf(pack.route);
      routes.push({ id, name: pack.name, metres, sent, loaded, removing });
    }
    return routes.sort((a, b) => b.sent - a.sent);
  }

  async function change(
    code: string,
    id: string,
    changes: Partial<SavedRoute>,
  ) {
    const saved = await files.read(code, id);
    if (saved) await files.write(code, id, { ...saved, ...changes });
  }

  async function remove(code: string, id: string) {
    const onWatch = !!(await files.read(code, id))?.loaded;
    if (onWatch) await change(code, id, { removing: true });
    else await files.remove(code, id);
    return answer(200, { onWatch });
  }

  async function matchWatch(code: string, request: Request) {
    const onWatch = readRouteIds(await readJson(request));
    if (!onWatch) return answer(400, { error: "That isn't a list of routes." });
    const routes: RouteSummary[] = [];
    const remove: string[] = [];
    for (const route of await list(code)) {
      const loaded = onWatch.includes(route.id);
      if (route.removing && loaded) remove.push(route.id);
      else if (route.removing) await files.remove(code, route.id);
      else {
        if (loaded !== route.loaded) await change(code, route.id, { loaded });
        if (!loaded) routes.push({ ...route, loaded });
      }
    }
    return answer(200, { routes, remove });
  }

  async function add(code: string, request: Request) {
    const text = await request.text();
    if (text.length > MAX_UPLOAD_LETTERS)
      return answer(413, { error: "That route is too big for the watch." });
    let body: unknown;
    try {
      body = JSON.parse(text);
    } catch {
      return answer(400, { error: "That isn't a route." });
    }
    const pack = readStoredRoute(body);
    if (!pack) return answer(400, { error: "That isn't a route." });
    const kept = (await list(code)).filter(({ removing }) => !removing);
    if (kept.length >= MAX_PER_WATCH)
      return answer(409, {
        error: `This watch has ${MAX_PER_WATCH} routes. Remove one first.`,
      });
    if ((await files.count()) >= MAX_ROUTES)
      return answer(507, { error: "The site is full." });
    const id = crypto.randomUUID().slice(0, 8);
    await files.write(code, id, { sent: now(), loaded: false, pack });
    return answer(200, { id });
  }

  async function load(
    code: string,
    id: string,
    part: number,
    withRelief: boolean,
  ) {
    const saved = await files.read(code, id);
    if (!saved || saved.removing)
      return answer(404, { error: "That route was removed." });
    const parts = splitRoute(saved.pack, withRelief);
    if (!parts[part]) return answer(400, { error: "There's no such part." });
    if (part === parts.length - 1 && !saved.loaded)
      await change(code, id, { loaded: true });
    return answer(200, { parts: parts.length, ...parts[part] });
  }

  return async (
    request: Request,
    caller: string,
    rawCode: string,
    id?: string,
  ) => {
    if (isTooFast(caller))
      return answer(429, { error: "Too many tries. Wait a minute." });
    const code = readCode(rawCode);
    if (!code)
      return answer(400, { error: "Scan the QR code on your watch again." });
    if (id === undefined) {
      if (request.method === "GET")
        return answer(200, { routes: await list(code) });
      if (request.method === "POST") return add(code, request);
    } else if (/^[0-9a-f]{8}$/.test(id)) {
      if (request.method === "GET") {
        const asked = new URL(request.url).searchParams;
        const part = Number(asked.get("part") ?? NaN);
        return load(code, id, part, asked.has("relief"));
      }
      if (request.method === "DELETE") return remove(code, id);
    } else if (id === "watch" && request.method === "POST") {
      return matchWatch(code, request);
    }
    return answer(405, { error: "Not allowed." });
  };
}

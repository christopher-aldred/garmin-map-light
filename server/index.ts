import { mkdir, readdir, rename, rm } from "node:fs/promises";
import { makeBusinessSearch } from "./business-search.js";
import { openBusinesses } from "./businesses.js";
import { makeIcon } from "./icon.js";
import { makeRouteApi } from "./routes.js";

declare const PAGE: string;
declare const STYLE: string;
declare const SCRIPT: string;
declare const WORKER: string;
declare const MANIFEST: string;

const folder = Bun.env.ROUTES_FOLDER ?? "/data/routes";
await mkdir(folder, { recursive: true });

const fileFor = (code: string, id: string) => `${folder}/${code}.${id}.json`;
const api = makeRouteApi({
  list: async (code) =>
    (await readdir(folder)).flatMap((file) => {
      const [owner, id, ending] = file.split(".");
      return owner === code && ending === "json" ? [id] : [];
    }),
  read: async (code, id) => {
    const file = Bun.file(fileFor(code, id));
    return (await file.exists()) ? file.json() : null;
  },
  write: async (code, id, route) => {
    const draft = `${folder}/${crypto.randomUUID()}.draft`;
    await Bun.write(draft, JSON.stringify(route));
    await rename(draft, fileFor(code, id));
  },
  remove: (code, id) => rm(fileFor(code, id), { force: true }),
  count: async () => (await readdir(folder)).length,
});

const searchBusinesses = makeBusinessSearch(
  await openBusinesses(Bun.env.BUSINESS_FOLDER ?? "/data"),
);

const security = {
  "Content-Security-Policy":
    "default-src 'none'; script-src 'self' https://unpkg.com/leaflet@1.9.4/; style-src 'self' https://unpkg.com/leaflet@1.9.4/; connect-src 'self' https://api.openstreetmap.org https://nominatim.openstreetmap.org https://routing.openstreetmap.de https://s3.amazonaws.com/elevation-tiles-prod/; img-src 'self' data: https://tile.openstreetmap.org; manifest-src 'self'; worker-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "X-Content-Type-Options": "nosniff",
  "X-Robots-Tag": "noindex",
};
const icon = (size: number) => {
  const image = makeIcon(size);
  return () =>
    new Response(image, { headers: { "Content-Type": "image/png" } });
};
const page = (body: string, type: string) => () =>
  new Response(body, {
    headers: { ...security, "Content-Type": `${type}; charset=utf-8` },
  });

const callerOf = (request: Request, server: Bun.Server<undefined>) =>
  request.headers.get("x-real-ip") ?? server.requestIP(request)?.address ?? "";

Bun.serve({
  port: Number(Bun.env.PORT ?? 3000),
  maxRequestBodySize: 130_000,
  routes: {
    "/": page(PAGE, "text/html"),
    "/style.css": page(STYLE, "text/css"),
    "/upload.js": page(SCRIPT, "text/javascript"),
    "/sw.js": page(WORKER, "text/javascript"),
    "/manifest.json": page(MANIFEST, "application/manifest+json"),
    "/icon-192.png": icon(192),
    "/icon-512.png": icon(512),
    "/share": () => Response.redirect("/?shared=none", 303),
    "/health": () => new Response("ok"),
    "/api/businesses": (request, server) =>
      searchBusinesses(request, callerOf(request, server)),
    "/api/routes/:code": (request, server) =>
      api(request, callerOf(request, server), request.params.code),
    "/api/routes/:code/:id": (request, server) =>
      api(
        request,
        callerOf(request, server),
        request.params.code,
        request.params.id,
      ),
  },
  fetch: () => new Response("Not found", { status: 404 }),
});

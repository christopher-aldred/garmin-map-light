self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) =>
  event.waitUntil(self.clients.claim()),
);

async function keepSharedFile(request) {
  const file = (await request.formData()).get("route");
  if (!(file instanceof File)) return Response.redirect("/?shared=none", 303);
  const cache = await caches.open("shared");
  await cache.put(
    "/shared-route",
    new Response(file, {
      headers: { "X-File-Name": encodeURIComponent(file.name) },
    }),
  );
  return Response.redirect("/?shared=file", 303);
}

self.addEventListener("fetch", (event) => {
  const { method, url } = event.request;
  if (method === "POST" && new URL(url).pathname === "/share")
    event.respondWith(keepSharedFile(event.request));
});

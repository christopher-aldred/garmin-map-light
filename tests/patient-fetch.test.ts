import { afterEach, expect, it, vi } from "vitest";
import { patientFetch } from "../lib/patient-fetch.js";

const answers = (...responses: Response[]) => {
  const fetched = vi.fn(async () => responses.shift() ?? new Response("ok"));
  vi.stubGlobal("fetch", fetched);
  return fetched;
};
const busy = (seconds: number) =>
  new Response(`Too much data. Please try again in ${seconds} seconds.`, {
    status: 509,
  });
const wait = vi.fn(async () => {});

afterEach(() => {
  vi.unstubAllGlobals();
  wait.mockClear();
});

it("waits as long as the map asks, then tries again", async () => {
  answers(busy(7));
  expect((await patientFetch("https://map.test", wait)).status).toBe(200);
  expect(wait).toHaveBeenCalledExactlyOnceWith(8);
});

it("gives up on a long wait, or when it stays busy", async () => {
  answers(busy(900));
  expect((await patientFetch("https://map.test", wait)).status).toBe(509);
  expect(wait).not.toHaveBeenCalled();
  const fetched = answers(busy(1), busy(1), busy(1), busy(1), busy(1));
  expect((await patientFetch("https://map.test", wait)).status).toBe(509);
  expect(fetched).toHaveBeenCalledTimes(4);
});

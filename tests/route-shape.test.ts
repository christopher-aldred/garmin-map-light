import { expect, it } from "vitest";
import { routeShape } from "../lib/route-shape.js";

it("fits the route in the middle of its box, with north up", () => {
  expect(routeShape([0, 0, 100, 0, 100, 50])).toBe(
    "5.0,27.5 35.0,27.5 35.0,12.5",
  );
});

it("keeps a long route short, from start to end", () => {
  const route = Array.from({ length: 1000 }, (_, i) => [i, i]).flat();
  const points = routeShape(route).split(" ");
  expect(points.length).toBeLessThanOrEqual(49);
  expect(points[0]).toBe("5.0,35.0");
  expect(points.at(-1)).toBe("35.0,5.0");
});

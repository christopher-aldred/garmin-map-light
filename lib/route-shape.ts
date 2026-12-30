export const SHAPE_SIZE = 40;
const EDGE = 5;
const MOST_POINTS = 48;

export function routeShape(route: number[]): string {
  const count = route.length / 2;
  const step = Math.max(1, (count - 1) / (MOST_POINTS - 1));
  const points: [number, number][] = [];
  for (let i = 0; i < count - 1; i += step)
    points.push([route[Math.round(i) * 2], route[Math.round(i) * 2 + 1]]);
  points.push([route[count * 2 - 2], route[count * 2 - 1]]);
  const xs = points.map(([x]) => x);
  const ys = points.map(([, y]) => y);
  const [west, east] = [Math.min(...xs), Math.max(...xs)];
  const [south, north] = [Math.min(...ys), Math.max(...ys)];
  const scale =
    (SHAPE_SIZE - EDGE * 2) / Math.max(east - west, north - south, 1);
  const place = (offset: number) =>
    (SHAPE_SIZE / 2 + offset * scale).toFixed(1);
  return points
    .map(
      ([x, y]) =>
        `${place(x - (west + east) / 2)},${place((south + north) / 2 - y)}`,
    )
    .join(" ");
}

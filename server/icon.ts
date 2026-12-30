import { crc32, deflateSync } from "node:zlib";

const COLOURS = [0x1f6b3a, 0xffd400, 0xffffff].map((colour) => [
  colour >> 16,
  (colour >> 8) & 255,
  colour & 255,
]);
const TRAIL = [
  [0.32, 0.78],
  [0.38, 0.6],
  [0.58, 0.54],
  [0.55, 0.36],
];

function onTrail(x: number, y: number) {
  return TRAIL.slice(1).some(([bx, by], i) => {
    const [ax, ay] = TRAIL[i];
    const [dx, dy] = [bx - ax, by - ay];
    const t = ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy);
    const near = Math.max(0, Math.min(1, t));
    return Math.hypot(x - ax - near * dx, y - ay - near * dy) < 0.04;
  });
}

function colourAt(x: number, y: number) {
  const inArrow = y > 0.18 && y < 0.42 && Math.abs(x - 0.55) < (y - 0.18) * 0.6;
  if (inArrow) return COLOURS[2];
  return COLOURS[onTrail(x, y) ? 1 : 0];
}

function chunk(type: string, data: Buffer) {
  const body = Buffer.concat([Buffer.from(type), data]);
  const part = Buffer.alloc(body.length + 8);
  part.writeUInt32BE(data.length, 0);
  body.copy(part, 4);
  part.writeUInt32BE(crc32(body), body.length + 4);
  return part;
}

export function makeIcon(size: number) {
  const rows: number[] = [];
  for (let y = 0; y < size; y++) {
    rows.push(0);
    for (let x = 0; x < size; x++) rows.push(...colourAt(x / size, y / size));
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header.set([8, 2], 8);
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", header),
    chunk("IDAT", deflateSync(Buffer.from(rows))),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

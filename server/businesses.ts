import { Database } from "bun:sqlite";
import { readdir, rename, rm } from "node:fs/promises";
import type { AsyncBuffer, RowGroup } from "hyparquet";
import type { LatLon } from "../lib/route-pack.js";
import {
  matchFor,
  readBusiness,
  wordsOf,
  type Business,
  type OverturePlace,
} from "./business-words.js";

const SOURCE = "https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com";
const UK = { west: -8.7, south: 49.8, east: 1.8, north: 60.9 };
const COLUMNS = [
  "names",
  "addresses",
  "basic_category",
  "taxonomy",
  "confidence",
  "operating_status",
  "bbox",
  "sources",
];
const LAYOUT = 1;
const MOST_FOUND = 40;
const MOST_MATCHES = 50_000;
const DAY_MILLIS = 86_400_000;
const PATIENCE_MILLIS = 60_000;
const TRIES = 4;

async function ask(path: string, headers?: Record<string, string>) {
  for (let tries = 1; ; tries++) {
    const signal = AbortSignal.timeout(PATIENCE_MILLIS);
    const answer = await fetch(`${SOURCE}/${path}`, { headers, signal })
      .then(async (it) => (it.ok ? await it.arrayBuffer() : null))
      .catch(() => null);
    if (answer) return answer;
    if (tries === TRIES) throw new Error(`No answer for ${path}`);
    await Bun.sleep(1000 * tries);
  }
}

const listing = async (query: string) =>
  new TextDecoder().decode(await ask(`?list-type=2&${query}`));

async function latestRelease() {
  const list = await listing("prefix=release/&delimiter=/");
  const names = [...list.matchAll(/<Prefix>release\/([\w.-]+)\/</g)];
  return names
    .map(([, name]) => name)
    .sort()
    .at(-1);
}

async function filesOf(release: string) {
  const list = await listing(`prefix=release/${release}/theme=places/`);
  const files = list.matchAll(/<Key>([^<]+)<\/Key>.*?<Size>(\d+)</gs);
  return [...files].map(([, path, size]): AsyncBuffer => ({
    byteLength: Number(size),
    slice: (start, end = Number(size)) =>
      ask(path, { Range: `bytes=${start}-${end - 1}` }),
  }));
}

function touchesUk({ columns }: RowGroup) {
  const edge = (name: string, side: "min_value" | "max_value") =>
    Number(
      columns.find(
        ({ meta_data }) => meta_data?.path_in_schema.join(".") === name,
      )?.meta_data?.statistics?.[side],
    );
  return (
    edge("bbox.xmin", "min_value") <= UK.east &&
    edge("bbox.xmax", "max_value") >= UK.west &&
    edge("bbox.ymin", "min_value") <= UK.north &&
    edge("bbox.ymax", "max_value") >= UK.south
  );
}

async function* readUk(file: AsyncBuffer) {
  const { parquetMetadataAsync, parquetReadObjects } =
    await import("hyparquet");
  const metadata = await parquetMetadataAsync(file);
  let rowStart = 0;
  for (const group of metadata.row_groups) {
    const rowEnd = rowStart + Number(group.num_rows);
    if (touchesUk(group))
      yield (await parquetReadObjects({
        file,
        metadata,
        columns: COLUMNS,
        rowStart,
        rowEnd,
        compressors: { ZSTD: (bytes) => Bun.zstdDecompressSync(bytes) },
      })) as OverturePlace[];
    rowStart = rowEnd;
  }
}

export async function buildBusinesses(release: string, path: string) {
  await rm(path, { force: true });
  const db = new Database(path, { create: true });
  db.run("PRAGMA journal_mode = OFF");
  db.run("PRAGMA synchronous = OFF");
  db.run(
    "CREATE TABLE business (id INTEGER PRIMARY KEY, name TEXT, area TEXT, lat REAL, lon REAL)",
  );
  db.run(
    "CREATE VIRTUAL TABLE words USING fts5(name, kind, area, tile, content='', columnsize=0, detail=column, tokenize='unicode61')",
  );
  const addBusiness = db.prepare("INSERT INTO business VALUES (?, ?, ?, ?, ?)");
  const addWords = db.prepare(
    "INSERT INTO words (rowid, name, kind, area, tile) VALUES (?, ?, ?, ?, ?)",
  );
  let id = 0;
  const addAll = db.transaction((businesses: Business[]) => {
    for (const business of businesses) {
      const { name, area, at } = business;
      const words = wordsOf(business);
      id++;
      addBusiness.run(id, name, area, at.lat, at.lon);
      addWords.run(id, words.name, words.kind, words.area, words.tile);
    }
  });
  for (const file of await filesOf(release)) {
    for await (const rows of readUk(file))
      addAll(rows.flatMap((row) => readBusiness(row) ?? []));
  }
  db.close();
  if (!id) throw new Error("No businesses in the release");
  return id;
}

export function findBusinesses(db: Database, text: string, here: LatLon) {
  const stretch = Math.cos((here.lat * Math.PI) / 180) ** 2;
  const find = db.query<
    Business["at"] & { name: string; area: string },
    [string, number, number, number, number, number]
  >(
    `SELECT name, area, lat, lon FROM business
     WHERE id IN (SELECT rowid FROM words WHERE words MATCH ? LIMIT ${MOST_MATCHES})
     ORDER BY (lat - ?) * (lat - ?) + (lon - ?) * (lon - ?) * ?
     LIMIT ${MOST_FOUND}`,
  );
  const matches = [
    matchFor(text, here),
    matchFor(text, here, true),
    matchFor(text),
  ];
  for (const match of matches) {
    const found = match
      ? find.all(match, here.lat, here.lat, here.lon, here.lon, stretch)
      : [];
    if (found.length) return found;
  }
  return [];
}

export async function openBusinesses(folder: string) {
  let db: Database | undefined;
  const prefix = `businesses-${LAYOUT}-`;
  const open = (name: string) => {
    db?.close();
    db = new Database(`${folder}/${name}`, { readonly: true });
  };

  async function refresh() {
    const release = await latestRelease();
    if (!release) throw new Error("No release listed");
    const name = `${prefix}${release}.db`;
    const files = await readdir(folder);
    if (!files.includes(name)) {
      const draft = `${folder}/businesses.draft`;
      const count = await buildBusinesses(release, draft);
      await rename(draft, `${folder}/${name}`);
      open(name);
      console.log(`Loaded ${count} businesses from ${release}`);
    }
    for (const file of files)
      if (file.startsWith("businesses-") && file !== name)
        await rm(`${folder}/${file}`, { force: true });
  }
  const keepFresh = () =>
    refresh().catch((error) => console.error("No new businesses", error));

  const files = await readdir(folder);
  const saved = files.filter(
    (file) => file.startsWith(prefix) && file.endsWith(".db"),
  );
  const newest = saved.sort().at(-1);
  if (newest) open(newest);
  void keepFresh();
  setInterval(keepFresh, DAY_MILLIS);
  return (text: string, here: LatLon) =>
    db ? findBusinesses(db, text, here) : [];
}

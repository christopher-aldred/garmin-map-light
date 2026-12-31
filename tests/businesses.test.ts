import { expect, it } from "vitest";
import { makeBusinessSearch } from "../server/business-search.js";
import {
  matchFor,
  readBusiness,
  wordsOf,
  type OverturePlace,
} from "../server/business-words.js";

const row = (changes: Partial<OverturePlace> = {}): OverturePlace => ({
  names: { primary: "Sainsbury's Local" },
  addresses: [
    {
      freeform: "1 High St",
      locality: "Sheffield",
      postcode: "S1 2AB",
      country: "GB",
    },
  ],
  basic_category: "gas_station",
  taxonomy: { primary: "gas_station" },
  confidence: 0.9,
  bbox: { xmin: -1.47, ymin: 53.38 },
  sources: [{ dataset: "meta" }],
  ...changes,
});

it("reads the name, address and place of a business", () => {
  expect(readBusiness(row())).toEqual({
    name: "Sainsbury's Local",
    area: "1 High St, Sheffield, S1 2AB",
    kinds: ["gas_station", "gas_station"],
    at: { lat: 53.38, lon: -1.47 },
  });
});

it("leaves out closed, doubtful, foreign and company-record places", () => {
  const left = [
    row({ operating_status: "permanently_closed" }),
    row({ confidence: 0.5 }),
    row({ addresses: [{ country: "IE" }] }),
    row({ names: {} }),
    row({
      sources: [
        { dataset: "BrightQuery" },
        { property: "/confidence", dataset: "Overture" },
      ],
    }),
  ];
  expect(left.map(readBusiness)).toEqual([null, null, null, null, null]);
});

it("finds a business by its name, kind, British word or town", () => {
  const business = readBusiness(row());
  expect(business && wordsOf(business)).toEqual({
    name: "sainsburys local",
    kind: "gas station petrol",
    area: "sheffield s1 2ab",
    tile: "t213x996",
  });
});

it("searches for plain words only, in the tiles around you", () => {
  expect(matchFor(`Sainsbury's" OR *`)).toBe(
    '{name kind area} : ("sainsburys" OR "sainsburyss") AND {name kind area} : ("or" OR "ors")',
  );
  expect(matchFor("cafes", undefined, true)).toBe(
    '({name kind area} : ("cafes" OR "cafess") OR kind : "cafe")',
  );
  const near = matchFor("cafe", { lat: 53.38, lon: -1.47 });
  expect(near).toContain("t213x996");
  expect(near.match(/t\d+x\d+/g)).toHaveLength(9);
  expect(matchFor("?!")).toBe("");
});

it("answers searches it can read, up to a limit", async () => {
  const found = [{ name: "Boots", area: "", lat: 53, lon: -1 }];
  const search = makeBusinessSearch(
    () => found,
    () => 0,
  );
  const ask = (query: string, caller = "a") =>
    search(new Request(`https://x.test/api/businesses?${query}`), caller);
  const good = ask("q=boots&lat=53&lon=-1");
  expect(good.status).toBe(200);
  expect(await good.json()).toEqual(found);
  for (const query of ["", "q=a", "q=a&lat=91&lon=0", "q=a&lat=x&lon=0"])
    expect(ask(query, "b").status).toBe(400);
  for (let i = 1; i < 30; i++) ask("q=boots&lat=53&lon=-1");
  expect(ask("q=boots&lat=53&lon=-1").status).toBe(429);
});

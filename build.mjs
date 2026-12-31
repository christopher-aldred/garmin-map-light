import { readFile } from "node:fs/promises";
import { build } from "esbuild";

const script = await build({
  entryPoints: ["web/upload.ts"],
  bundle: true,
  minify: true,
  format: "esm",
  write: false,
});
const { dependencies } = JSON.parse(await readFile("package.json", "utf8"));
const reader = `hyparquet@${dependencies.hyparquet}`;
const text = async (file) => JSON.stringify(await readFile(file, "utf8"));
await build({
  entryPoints: ["server/index.ts"],
  bundle: true,
  minifySyntax: true,
  minifyWhitespace: true,
  platform: "node",
  format: "esm",
  outfile: "dist/site.ts",
  alias: { hyparquet: reader },
  external: [reader, "bun:sqlite"],
  define: {
    PAGE: await text("web/index.html"),
    STYLE: await text("web/style.css"),
    WORKER: await text("web/sw.js"),
    MANIFEST: await text("web/manifest.json"),
    SCRIPT: JSON.stringify(script.outputFiles[0].text),
  },
});

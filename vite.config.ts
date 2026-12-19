import { createHash } from "node:crypto";
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, posix, relative, resolve, sep } from "node:path";
import { defineConfig, type Plugin } from "vite";

/**
 * Writes every built file, and a hash of them all, into dist/sw.js, so the service
 * worker can cache the whole app on install. Any change to the app or the worker
 * changes the hash, which gives the deploy a fresh cache.
 */
function precache(): Plugin {
  let outDir = "";
  return {
    name: "groan-tubes:precache",
    apply: "build",
    configResolved(config) {
      outDir = resolve(config.root, config.build.outDir);
    },
    closeBundle() {
      const swPath = join(outDir, "sw.js");
      const sw = readFileSync(swPath, "utf8");
      const files = readdirSync(outDir, { recursive: true, withFileTypes: true })
        .filter((d) => d.isFile() && !d.name.startsWith(".") && d.name !== "sw.js")
        .map((d) => relative(outDir, join(d.parentPath, d.name)).split(sep).join(posix.sep))
        .sort();
      const hash = createHash("sha256").update(sw);
      for (const f of files) hash.update(f).update(readFileSync(join(outDir, f)));
      const build = { version: hash.digest("hex").slice(0, 12), files };

      const placeholder = /^const BUILD = .*;$/m;
      if (!placeholder.test(sw)) throw new Error("sw.js: no `const BUILD = …;` line to fill in");
      writeFileSync(swPath, sw.replace(placeholder, () => `const BUILD = ${JSON.stringify(build)};`));
    },
  };
}

// Relative base so the build works at any path (GitHub Pages serves it at /groan-tubes/).
export default defineConfig({
  base: "./",
  plugins: [precache()],
});

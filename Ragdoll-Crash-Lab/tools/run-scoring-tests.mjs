// Backwards-compatible entry point. The former crash-scoring suite was retired with the old mode;
// route the established command to focused Egg Retrieval configuration/math/migration/integration
// checks instead.
import { spawnSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";
const root = path.dirname(fileURLToPath(import.meta.url));
for (const name of ["run-egg-retrieval-tests.mjs", "run-client-boot.mjs"]) {
  const result = spawnSync(process.execPath, [path.join(root, name)], { stdio: "inherit", env: process.env });
  if (result.error) {
    console.error(result.error.message);
    process.exit(2);
  }
  if ((result.status ?? 1) !== 0) process.exit(result.status ?? 1);
}

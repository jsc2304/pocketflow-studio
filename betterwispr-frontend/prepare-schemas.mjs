import { readlinkSync, symlinkSync } from "node:fs";

// Varlock discovers .env.schema relative to each app. Never overwrite local configuration.
for (const name of ["apps/server", "apps/web", "packages/infra"]) {
  const schema = new URL("./" + name + "/.env.schema", import.meta.url);
  try {
    symlinkSync(".env.example", schema);
  } catch (error) {
    if (error.code !== "EEXIST" || readlinkSync(schema) !== ".env.example") throw error;
  }
}

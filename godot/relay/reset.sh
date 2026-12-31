#!/usr/bin/env bash
set +x
set -euo pipefail
cd "$(dirname "$0")"
# Only send the administrator credential to the operator’s private Worker origin.
node --input-type=module <<'JS'
import {readFileSync} from "node:fs";
import {homedir} from "node:os";
const base = (process.env.XDG_CONFIG_HOME || homedir()+"/.config")+"/dead-silly/";
const url = readFileSync(base+"worker-origin","utf8").trim();
if (!/^wss:\/\/dead-silly-relay\.[a-z0-9-]+\.workers\.dev\/?$/.test(url))
  throw Error("Check the release relay address first.");
const file = base+"relay-reset";
const secret = readFileSync(file, "utf8").trim();
const r = await fetch(new URL("/reset", url.replace("wss:","https:")), {
  method:"POST", redirect:"error", headers:{Authorization:"Bearer "+secret}
});
if (!r.ok) throw Error("Room reset failed: "+r.status);
console.log("Rooms closed. Daily use preserved.");
JS

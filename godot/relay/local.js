import {Miniflare} from "miniflare";
import {randomUUID} from "node:crypto";
export async function local(bindings = {}, port = 8405) {
  const mf = new Miniflare({
    rootPath:import.meta.dirname, host:"127.0.0.1", port, modules:true, scriptPath:"worker.js",
    compatibilityDate:"2026-05-01",
    durableObjects:{ROOMS:{className:"Rooms", useSQLite:true}},
    bindings:{RESET_TOKEN:randomUUID(), ...bindings}
  });
  await mf.ready;
  return mf;
}
if (process.argv[1]?.endsWith("/local.js")) {
  const mf = await local({}, Number(process.argv[2] || 8405));
  console.log("Ready");
  for (const s of ["SIGINT","SIGTERM"]) process.once(s, async () => {await mf.dispose();process.exit(0);});
}

{
const G = window.GAME, $ = s => document.querySelector(s), view = $("#view"), sheet = $("#sheet"), body = $("#body");
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const ic = n => G.icons[n] ? `<span class="i" aria-hidden="true">${G.icons[n]}</span>` : "";
const num = v => Number(v).toLocaleString("en-US", { maximumFractionDigits: v < 20 ? 2 : 0 });
const by = (t, id) => G[t].find(x => x.id === id);
const has = m => !!G.models[m];
const pose = m => { const [k, x, y, c, r] = G.models[m]; return `<span class="m ${k}" role="img" style="background-image:url(img/${k}.webp);background-size:${c * 100}% ${r * 100}%;background-position:${c > 1 ? x / (c - 1) * 100 : 0}% ${r > 1 ? y / (r - 1) * 100 : 0}%"></span>`; };
const TIERS = G.tiers.map(t => t.id), RARITY = { mild: "#5cc7b2", spicy: "#ff9a3c", unhinged: "#e8429a" }, LOOT = { grey: "#b4bace", blue: "#6fa8ff", purple: "#b98aff", pink: "#ff8fc6", gold: "#ffc63f" };
const RARE = { grey: "Plain", blue: "Good", purple: "Great", pink: "Fancy", gold: "Golden" };

const chips = (name, list, now, cls = "") => `<div class="chips ${cls}" data-set="${name}">${list.map(([v, t]) => `<button data-v="${v}" aria-pressed="${v === now}">${t}</button>`).join("")}</div>`;
const video = (n, more = "") => G.clips[n] ? `<video src="${G.clips[n]}#t=0.5" muted loop playsinline preload="metadata" ${more}></video>` : "";
const st = { map: "resort", cast: "resort", school:"all", cardKind:"all", forSpell:"all", level: 0, kinds: new Set(["views", "names"]), tier: "all", rar: "all", gkind: "all", curve: "zombie_hp", players: "1" };

// ---- things on the map: kind -> group, icon, name, what it does
const P = G.price, E = G.economy, keys = G.keys, crate = G.crates[0];
const resort = G.maps.resort;
const picture = id => by("play", id).img;
const cost = n => `${num(n)} points`;
const totalWeight = Object.values(crate.odds).reduce((sum, v) => sum + v, 0);
const odds = Object.entries(crate.odds).map(([k, v]) => `${num(100 * v / totalWeight)}% ${k}`).join(" · ");
const barText = `The menu turns after each sale. Keep up to ${E.bar.most} drinks at once. The next one replaces the drink with the least time left.`;
const THING = {
  box: ["box", "box", "Claw Machine", `${cost(P.box)} for a random gun. The machine moves after a few goes. Later rounds give better tiers.`, "prop_box"],
  machine: ["up", "machine", "Gun Wash", `${cost(P.wash)} per gun. Gain damage and ammo. Epic guns and up get a special effect. Others get fire, ice or lightning. The deck gets stronger cards, never more cards.`, "prop_machine"],
  bench: ["up", "bench", "Tinker Bench", `Switch on the power first. Raise your gun’s tier, buy ammo or add a mod from ${cost(P.mod[0])}. Hold ${keys.interact} between rounds for the full list.`, "prop_bench"],
  tutor: ["up", "tutor", "Blip tutor", "Buy upgrades for Blip here. Other spells grow through glow-ups.", "prop_altar_tutor"],
  power: ["odd", "power", "Power lever", "Wakes the snack stalls, benches and Plughole. At the resort it also lets you start the pumps.", "prop_power"],
  goose: ["odd", "goose", "The goose", `Pay ${E.goose.bribes} bribes of ${cost(E.goose.cost)} to get the Goose Launcher.`, "prop_goose_stand"],
  toilet: ["odd", "help", "The toilet", `Flush every ${G.flush} s. You might get points, a power-up, a sale or an angry tenant.`, "prop_toilet"],
  shrine: ["odd", "quest", "The Big Drain", "Bring the lost flip-flops here, then kill zombies next to it.", "prop_shrine"],
  portal: ["odd", "tunnel", "The Plughole", "Takes the team to the boss when the quest is ready.", "prop_portal"],
  dial: ["odd", "eye", "Quest dial", "Match the dials to the painted signs on the walls.", "prop_dial"],
  exit: ["odd", "door", "Way back", "Brings you back to the map."],
  case: ["gear", crate.icon, `Crate · ${crate.name}`, `${crate.desc} ${odds}.`, "prop_case_stash", crate.cost],
  slots: ["rides", "dice", "Slot machine", `Usually pays nothing. The jackpot has a chance of ${G.slots.chance * 100}% per pull. It spits out points, guns and power-ups.`, null, G.slots.cost],
  bar: ["rides", "jug", "Rooftop bar", barText],
  diving_board: ["rides", "zoomies", "Diving board", `Jump near the tip. Keep time as you land to spring higher. Up to ${G.toss} zombies on the board can go flying.`],
  lazy_river: ["rides", "status_wet", "Lazy river", `The current carries you and the dead clockwise at up to ${resort.items.find(i => i.id === "lazy_river").speed} m/s. Walk out at the bank.`],
  big_slide: ["rides", "zoomies", "Big Slide", `Ride down from the roof at up to ${G.slide} m/s. Zombies slide down and crawl back up. Watch for wax or a jam.`]
};
const featureId = i => i.pump || i.surge || (i.kind === "ride" ? i.id : i.kind);
const featureRoom = id => resort.rooms[resort.items.find(i => featureId(i) === id).room].name;
for (const item of resort.items.filter(i => i.surge)) {
  const pump = resort.items.find(i => i.id === item.feed).pump;
  const wave = item.surge === "wave", s = G.surges[item.surge];
  const source = wave ? "Blue pump" : "Red boiler", target = wave ? "Wave button" : "Steam room";
  THING[pump] = ["rides", "power", source, `Turn the power on. Hold ${keys.interact} at the wheel for ${G.pumps[pump]} s to start it for free. Feeds the ${target.toLowerCase()} in ${featureRoom(item.surge).replace(/^The /, "the ")}.`];
  const effect = wave ? "The wave kills small zombies and pushes big ones back. It sweeps players under without killing them."
    : `Steam kills up to ${s.most} small zombies. It can down you. A friend can help at the valve. Alone, you keep at least ${s.alone * 100}% health.`;
  THING[item.surge] = ["rides", wave ? "status_wet" : "warning", target, `Start the ${source.toLowerCase()} in ${featureRoom(pump).replace(/^The /, "the ")} first. ${effect} Ready again in ${s.rest} rounds.`, null, s.cost];
}
const GROUPS = [["views", "eye", "Photos"], ["guns", "gun_rifle", "Wall guns"], ["box", "box", "Claw Machines"], ["gear", crate.icon, "Crate"], ["perks", "jug", "Snack stalls"], ["up", "bench", "Upgrades"], ["rides", "dice", "Resort fun"], ["doors", "door", "Doors"], ["odd", "goose", "Odd things"], ["names", "info", "Room names"]];
function thing(it) {
  if (it.kind === "wallbuy") { const w = by("weapons", it.weapon); return { g: "guns", icon: w.icon, name: w.name, price: it.cost, open: () => weapon(it.weapon) }; }
  if (it.kind === "perk") { const p = by("perks", it.perk); return { g: "perks", icon: p.icon, name: p.name, price: p.cost, open: () => perk(it.perk) }; }
  if (it.kind === "altar") { const s = by("schools", it.school); return { g: "up", icon: s.icon, name: `${s.name} altar`, price: E.altar_cost, open: () => school(it.school) }; }
  const id = featureId(it), [g, icon, name, , , price] = THING[id];
  return {g, icon, name, price, open: () => feature(id)};
}
function feature(id) {
  const [group, , name, desc, model, price] = THING[id];
  const shot = by("play", id);
  show(`<h2>${esc(name)}</h2>${price ? `<span class="tag">${cost(price)}</span>` : ""}
    ${group === "rides" && id !== "bar" ? `<p>${esc(featureRoom(id))}</p>` : ""}
    ${shot ? `<img class="full" src="${shot.img}" alt="${esc(shot.name)}">` : model ? `<div class="hero">${pose(model)}</div>` : ""}
    <p>${esc(desc)}</p>${id === "tutor" ? G.blip.ups.map(up).join("") : id === "bar" ? drinks() : id === "case" ? cratePlaces() + loot() : ""}`);
}

const M = () => G.maps[st.map], FLOORS = { "2": "Roof", "1": "First floor", "0": "Ground floor", "-1": "Cellar" };
const depth = m => Math.max(...Object.values(m.rooms).filter(r => !r.apart).flatMap(r => r.rects.map(q => q[3] + 2))) * 2;
const nice = f => f.replace(/^\d+_/, "").replace(/_/g, " ").replace(/^./, c => c.toUpperCase());
const shotName = r => r.map === "resort" ? nice(r.file.replace("change_", "")) : G.maps[r.map].rooms[r.room]?.name + (r.file.endsWith("_1") ? ", other side" : "");

let zoom = { s: 1, x: 0, y: 0 }, fill;
function mapPage() {
  const m = M(), W = m.size[0] * 2, H = depth(m), lv = st.map === "resort" ? st.level : 0;
  const shots = G.rooms.filter(r => r.map === st.map && !r.file.startsWith("change_")), here = shots.filter(r => r.level === lv && !m.rooms[r.room]?.apart), away = shots.filter(r => m.rooms[r.room]?.apart), changes = G.rooms.filter(r => r.map === st.map && r.file.startsWith("change_"));
  const at = (p, cls, html, extra = "") => `<button class="pin ${cls}" style="left:${p[0] / W * 100}%;top:${p[2] / H * 100}%;${extra}`;
  const items = m.items.filter(i => i.level === lv && !m.rooms[i.room]?.apart);

  view.innerHTML = `<h1>${esc(m.name)}</h1><p class="lead">${esc(m.desc)}</p>
  ${chips("map", Object.entries(G.maps).map(([k, v]) => [k, esc(v.name)]), st.map)}
  ${st.map === "resort" ? chips("level", [2, 1, 0, -1].map(l => [String(l), FLOORS[l]]), String(lv)) : ""}
  <div class="wrap"><div class="mapbox" id="box" style="--r:${W / H}"><div class="layer" id="layer"><img src="map/${st.map}_${lv}.webp" alt="${esc(m.name)} from above">
  ${st.kinds.has("names") ? Object.values(m.rooms).filter(r => r.level === lv && !r.apart && (!r.passage || st.map === "resort") && r.name).map(r => { const q = r.rects[0]; return (q[2] - q[0]) * (q[3] - q[1]) < 12 ? "" : `<span class="name" style="left:${(q[0] + q[2] + 1) / W * 100}%;top:${(q[1] + q[3] + 1) / H * 100}%">${esc(r.name)}</span>`; }).join("") : ""}
  ${st.kinds.has("doors") ? m.doors.filter(d => d.level === lv && d.cost).map(d => at(d.pos, "", "") + `" data-door="${d.id}" aria-label="Door: ${esc(d.label)}">${ic("door")}</button>`).join("") : ""}
  ${items.map(i => { const t = thing(i); return st.kinds.has(t.g) ? at(i.pos, "", "") + `" data-item="${i.id}" aria-label="${esc(t.name)}">${ic(t.icon) || ic("info")}</button>` : ""; }).join("")}
  ${st.kinds.has("views") ? here.map(r => at(r.eye, "eye", "", `--r:${Math.atan2(r.at[0] - r.eye[0], r.eye[2] - r.at[2])}rad;`).replace(/;$/, "") + `" data-shot="${r.file}" aria-label="Photo: ${esc(shotName(r))}"><b></b>${ic("eye")}</button>`).join("") : ""}
  </div></div>
  <div class="beside"><div class="chips" id="kinds"><div class="zoom"><button data-z="1.6" aria-label="Zoom in">+</button><button data-z="0.625" aria-label="Zoom out">−</button></div>${GROUPS.filter(([k]) => k !== "rides" || st.map === "resort").map(([k, i, t]) => `<button data-k="${k}" aria-pressed="${st.kinds.has(k)}">${ic(i)}${t}</button>`).join("")}</div>
  ${here.length ? `<div class="strip side">${here.map(r => `<button class="shot" data-shot="${r.file}"><img loading="lazy" src="room/${r.map}_${r.file}.webp" alt=""><span>${esc(shotName(r))}</span></button>`).join("")}</div>` : ""}</div></div>
  <h2>What is where${st.map === "resort" ? `, ${FLOORS[lv].toLowerCase()}` : ""}</h2><p class="lead">This is the base layout. Altars, stalls, the crate, power and the Gun Wash can move between runs. The Claw Machine starts at random in one of ${m.start_boxes.length} spots.</p>
  <div class="where">${Object.entries(m.rooms).filter(([k, r]) => r.level === lv || r.apart && lv === 0).map(([k, r]) => { const l = m.items.filter(i => i.room === k), d = m.doors.filter(d => d.a === k || d.b === k); return !r.name ? "" : `<div class="room" ${attr("room:"+st.map+"."+k,r.name)}><h3>${esc(r.name)}</h3>${d.length ? `<div class="lead">Doors: ${d.map(d => `${esc(m.rooms[d.a === k ? d.b : d.a]?.name)}${d.cost ? " " + num(d.cost) : ""}`).join(", ")}</div>` : ""}<ul>${l.map(i => { const t = thing(i); return `<li><button data-item="${i.id}">${ic(t.icon)}<span>${esc(t.name)}${t.price ? ` <b>${num(t.price)}</b>` : ""}</span></button></li>`; }).join("")}</ul></div>`; }).join("")}</div>
  <h2>What changes from run to run</h2><p class="lead">Each group picks one option per run. The host sees tonight's layout in the lobby.</p>
  ${changes.length ? `<div class="strip">${changes.map(r => `<button class="shot" data-shot="${r.file}"><img loading="lazy" src="room/${r.map}_${r.file}.webp" alt=""><span>${esc(shotName(r))}</span></button>`).join("")}</div>` : ""}
  <div class="where">${m.variants.map(v => `<div class="room" ${attr("layout:"+st.map+"."+v.id,v.name)}><h3>${esc(v.name)}</h3><p>${v.id === "luggage" ? v.options.map(o => esc(m.rooms[o.id].name)).join(", ") : v.options.filter(o => o.say).map(o => esc(o.say)).join("<br>") || `${v.options.length} different places.`}</p></div>`).join("")}</div>
  ${away.length ? `<h2>Off the map</h2><div class="pics">${away.map(r => fig(`room/${r.map}_${r.file}.webp`, shotName(r))).join("")}</div>` : ""}`;
  $("#layer").style.aspectRatio = W / H; panzoom();
}
const fig = (src, name, desc = "") => `<figure ${attr("picture:"+src,name)}><button data-big="${src}" data-name="${esc(name)}"><img loading="lazy" src="${src}" alt="${esc(name)}"></button><figcaption>${esc(name)}${desc ? `<small>${esc(desc)}</small>` : ""}</figcaption></figure>`;

function panzoom() {
  const box = $("#box"), layer = $("#layer"), pts = new Map(); let last = null, moved = 0;
  const put = () => { const w = box.clientWidth, h = box.clientHeight, H = layer.offsetHeight * zoom.s, fit = (v, a, b) => b <= a ? (a - b) / 2 : Math.min(0, Math.max(a - b, v)); zoom.x = fit(zoom.x, w, w * zoom.s); zoom.y = fit(zoom.y, h, H);
    layer.style.transform = `translate(${zoom.x}px,${zoom.y}px) scale(${zoom.s})`; layer.style.setProperty("--k", Math.pow(zoom.s, -0.8)); box.classList.toggle("in", H > h + 2); };
  const by = (f, cx, cy) => { const s = Math.min(8, Math.max(1, zoom.s * f)), k = s / zoom.s; zoom = { s, x: cx - (cx - zoom.x) * k, y: cy - (cy - zoom.y) * k }; put(); };
  const pos = e => { const r = box.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; };
  const mid = () => { const p = [...pts.values()]; return p.length < 2 ? { c: p[0], d: 0 } : { c: [(p[0][0] + p[1][0]) / 2, (p[0][1] + p[1][1]) / 2], d: Math.hypot(p[0][0] - p[1][0], p[0][1] - p[1][1]) }; };
  box.addEventListener("wheel", e => { if (zoom.s <= 1 && e.deltaY > 0) return; e.preventDefault(); by(Math.exp(-e.deltaY * 0.0016), ...pos(e)); }, { passive: false });
  box.addEventListener("pointerdown", e => { pts.set(e.pointerId, pos(e)); last = mid(); if (pts.size === 1) moved = 0; });
  box.addEventListener("pointermove", e => { if (!pts.has(e.pointerId)) return; pts.set(e.pointerId, pos(e)); const m = mid(); if (!last) return;
    moved += Math.hypot(m.c[0] - last.c[0], m.c[1] - last.c[1]) + Math.abs(m.d - last.d); if (moved > 6 && !box.hasPointerCapture(e.pointerId)) box.setPointerCapture(e.pointerId);
    zoom.x += m.c[0] - last.c[0]; zoom.y += m.c[1] - last.c[1]; if (last.d && m.d) by(m.d / last.d, ...m.c); else put(); last = m; });
  for (const t of ["pointerup", "pointercancel"]) box.addEventListener(t, e => { pts.delete(e.pointerId); last = pts.size ? mid() : null; });
  box.addEventListener("click", e => { if (moved > 6) { e.stopPropagation(); e.preventDefault(); } }, true);
  box.addEventListener("dblclick", e => by(2, ...pos(e)));
  fill = z => { zoom = z || { s: Math.max(1, box.clientHeight / layer.offsetHeight), x: 0, y: 0 }; if (!z) zoom.x = (box.clientWidth - box.clientWidth * zoom.s) / 2; put(); }; fill();
  view.querySelector(".zoom").addEventListener("click", e => { const z = e.target.closest("[data-z]"); if (z) by(+z.dataset.z, box.clientWidth / 2, box.clientHeight / 2); });
}

// ---- detail sheet
function show(html, subject = "") { body.innerHTML = html; body.dataset.subject = subject; decorate(body); if (!sheet.open) sheet.showModal(); sheet.scrollTop = 0; if (!matchMedia("(prefers-reduced-motion:reduce)").matches) body.querySelectorAll("video[muted]:not(.film video)").forEach(v => v.play().catch(() => {})); }
const info = (name, desc, model, fl, subject) => show(`<h2>${esc(name)}</h2>${model && has(model) ? `<div class="hero">${pose(model)}</div>` : ""}<p>${esc(desc)}</p>${fl ? `<p class="fl">${esc(fl)}</p>` : ""}`, subject);
function photo(file) {
  const r = G.rooms.find(r => r.map === st.map && r.file === file), list = G.rooms.filter(x => x.map === st.map && x.level === r.level && x.file.startsWith("change_") === file.startsWith("change_")), i = list.indexOf(r), to = n => list[(i + n + list.length) % list.length].file;
  show(`<h2>${esc(shotName(r))}</h2><p>${esc(M().rooms[r.room]?.name || "")}</p><img class="full" src="room/${r.map}_${r.file}.webp" alt=""><div class="chips"><button data-shot="${to(-1)}">Previous</button><button data-shot="${to(1)}">Next</button></div>`, "photo:"+st.map+"."+file);
  document.querySelectorAll(".pin.on,.shot.on").forEach(e => e.classList.remove("on")); view.querySelectorAll(`[data-shot="${file}"]`).forEach(e => e.classList.add("on"));
}
let W = null;
function weapon(id, tier, up) {
  if (id === "cards") return show(`<h2>${esc(deck.name)}</h2><img class="full" src="${picture("deck")}" alt="The Lunch Tray">
    <p>${deckText}</p><p>${deckFind}</p><h3>Gun Wash · ${cost(P.wash)}</h3><p>${washed}</p><p>${esc(G.sigs[id].name)} · ${esc(G.sigs[id].desc)}</p>
    <div class="chips"><button data-page="toys">View all ${cardCount} cards and glow-ups</button></div>`);
  const w = by("weapons", id), nat = TIERS.indexOf(w.native); W = { id, tier: tier ?? nat, up: !!up };
  const n = G.guns[id].find(r => r.tier === W.tier && r.packed === W.up), t = G.tiers[W.tier], sig = G.sigs[id], model = !up && has(`tier_${id}_${W.tier}`) ? `tier_${id}_${W.tier}` : `gun_${id}${up ? "_up" : ""}`;
  const wall = Object.values(G.maps).flatMap(m => m.items.filter(i => i.weapon === id).map(i => `${m.name}, ${m.rooms[i.room]?.name || ""} · ${cost(i.cost)}`)), mods = G.mods.filter(m => m.kinds.includes(w.kind));
  const usesAmmo = !["melee","shield"].includes(w.kind);
  const boom = usesAmmo && w.kind !== "hitscan", sure = n.body >= 1e5;
  show(`<h2>${esc(up ? w.pap_name || w.name : w.name)}</h2><span class="tag" style="background:${t.color}">${t.name}</span> <span class="meta">${esc(w.class)}</span><div class="hero">${pose(model)}</div>
  <p>${esc(w.desc)}</p><p class="fl">${esc(w.flavor)}</p>
  <div class="chips" data-w="tier" style="--c:${t.color}">${G.tiers.slice(nat).map((x, k) => `<button data-v="${nat + k}" aria-pressed="${nat + k === W.tier}">${x.name}</button>`).join("")}</div>
  <div class="chips" data-w="up"><button data-v="0" aria-pressed="${!up}">As found</button><button data-v="1" aria-pressed="${!!up}">Gun Washed</button></div>

  <dl>${[["Damage per hit", sure ? "Kills" : num(n.body)], ...(w.head > 1 && !sure ? [["To the head", num(n.head)]] : []), ...(w.pellets > 1 ? [["Pellets", w.pellets]] : []), ...(sure || !n.body || !usesAmmo ? [] : [["Damage per second", num(n.sustained_dps)]]), ...(usesAmmo ? [["Shots a minute", num(n.rpm)], ["Magazine", num(n.mag)], ["Spare ammo", num(n.reserve)], ["Reload", n.reload ? n.reload + " s" : "None"]] : []), ["Range", w.range + " m"], ["Mod slots", w.mods]].map(([a, b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join("")}</dl>
  ${boom && n.body ? "<p class=\"meta\">Direct hit only. Blasts and lasting effects come on top.</p>" : n.body && usesAmmo ? "<p class=\"meta\">Damage per second includes reloading.</p>" : ""}
  ${sig ? `<div class="subject" ${attr("signature:"+id,sig.name)}><h3>Gun Wash special: ${esc(sig.name)}</h3><p>${esc(sig.desc)}</p><p class="fl">${esc(sig.flavor)}</p><p class="meta">Wakes up once the gun is epic or better.</p></div>` : ""}
  ${G.clips[id] ? `<h3>In action</h3>${video(id, "class=full controls")}` : ""}
  <h3>Where to get it</h3><p>${wall.length ? wall.map(esc).join("<br>") + "<br>" : ""}${id === "goose" ? "Bribe the goose<br>" : ""}${crate.guns[id] ? "Crate<br>" : ""}${w.box ? "Claw Machine or slot jackpot" : id === "pistol" ? "Everybody starts with it" : id === "violet" ? "Prize for beating the boss" : ""}</p>
  <h3>Mods that fit</h3><div class="links">${mods.map(m => `<details ${attr("mod:"+m.id,m.name)}><summary>${esc(m.name)}</summary>${esc(m.desc)}</details>`).join("") || "None"}</div>`);
}
function perk(id) { const p = by("perks", id); show(`<h2>${esc(p.name)}</h2><span class="tag" style="background:${p.color}">${num(p.cost)} points</span><div class="hero">${pose("prop_perk_" + id)}</div><p>${esc(p.desc)}</p><p class="fl">${esc(p.flavor)}</p>`); }
const cap = s => s[0].toUpperCase() + s.slice(1);
const tiers = Object.keys(G.glow.odds);
const needs = g => {
  const r = g.requires || {};
  return [g.spell && by("spells", g.spell).name, r.weapon && by("weapons", r.weapon).name,
    r.school && `a spell from ${by("schools", r.school).name}`, r.any_school && "a spell",
    r.class?.join(" or "), r.players && "friends", r.native?.join(" or ")].filter(Boolean).join(" and ");
};
const kinds = { stat: "Stats", passive: "Trick", quest: "Quest", weapon: "Gun", ability: "Magic" };
function glow(g) {
  return `<article ${attr("glow:"+g.id,g.name)} class="card glow" style="--c:${RARITY[g.rarity]}"><div class="txt">
    <div class="heading">${ic(g.icon)}<div><h3>${esc(g.name)}</h3><span class="meta">${cap(g.rarity)} · ${kinds[g.kind]}${g.stack > 1 ? ` · up to ${g.stack} times` : ""}</span></div></div>
    <p>${esc(g.desc)}</p>${needs(g) ? `<p class="meta">Needs ${esc(needs(g))}</p>` : ""}<p class="fl">${esc(g.flavor)}</p></div></article>`;
}
function spell(s) {
  const extra = s.mana_per_m ? ` + ${s.mana_per_m} per metre` : s.mana_s ? ` + ${s.mana_s}/s and ${s.mana_w}/s per unit of weight` : "";
  const buffs = tiers.flatMap(t => G.glows.filter(g => g.spell === s.id && g.rarity === t));
  return `<article class="spell" ${attr("spell:"+s.id,s.name)}>${video(s.id, "controls")}<div class="txt"><h3>${esc(s.name)}</h3>
    <span class="meta">${cost(s.cost)} · ${s.mana} mana${extra} · ${s.cd} s wait${s.cd_early ? ` (${s.cd_early} s if you let go early)` : ""}</span>
    <p>${esc(s.desc)}</p><p class="fl">${esc(s.flavor)}</p>
    <details><summary>${buffs.length} glow-ups</summary>${buffs.map(g => `<div class="buff" ${attr("glow:"+g.id,g.name)}><span class="tag" style="background:${RARITY[g.rarity]}">${cap(g.rarity)}</span> <b>${esc(g.name)}</b><p>${esc(g.desc)}</p></div>`).join("")}</details></div></article>`;
}
const up = u => `<div class="row" ${attr("blip:"+u.id,u.name)}>${ic(u.icon)}<div><h3>${esc(u.name)}</h3><span class="meta">${cost(u.cost)}${u.needs?.ups ? ` · needs ${u.needs.ups.map(id => esc(G.blip.ups.find(x => x.id === id).name)).join(", ")}` : ""}</span><p>${esc(u.desc)}</p></div></div>`;
const schoolSpells = s => `<div class="spells">${s.spells.map(id => spell(by("spells", id))).join("")}</div>`;
const altarTip = `Look at a spell and press ${keys.interact}. Full slots? Press ${keys.cast} or ${keys.cast2} at the altar to swap. Taking a spell back is free.`;
function school(id) {
  const s = by("schools", id);
  show(`<h2>${esc(s.name)} altar</h2><p>${altarTip}</p>${schoolSpells(s)}`);
}
function magicPage() {
  const b = G.blip, schools = G.schools.filter(s => st.school === "all" || st.school === s.id);
  view.innerHTML = `<h1>${G.spells.length} spells</h1>
    <p class="lead">${E.spell_slots} slots, any school. All ${G.schools.length} schools are on every map. Each spell costs ${cost(E.altar_cost)}. You share ${G.mana} mana across your spells. It fills back up.</p>
    <p>Cast with <kbd>${keys.cast}</kbd> or <kbd>${keys.cast2}</kbd>. Hold <kbd>${keys.wheel}</kbd> for the wheel. Blip has its own key, <kbd>${keys.blip}</kbd>.</p>
    <details><summary>Buying, swapping and glow-ups</summary><p>${altarTip} Triple Major adds a slot on ${keys.cast3}.</p>
    <p>Glow-ups improve the spells you carry. Swap a spell out and its glow-ups sleep until you take it back.</p>
    <div class="pics">${["altar","wheel"].map(k => fig(picture(k), by("play", k).name)).join("")}</div></details>
    ${chips("school", [["all", "All"], ...G.schools.map(s => [s.id, esc(s.name)]), ["blip", "Blip"]], st.school)}
    ${schools.map(s => `<section class="school" style="--c:${s.color}"><div ${attr("school:"+s.id,s.name)}>${ic(s.icon)}<div><h2>${esc(s.name)}</h2><p>${s.spells.map(id => esc(by("spells", id).name)).join(" · ")}</p></div></div>${schoolSpells(s)}</section>`).join("")}
    ${["all", "blip"].includes(st.school) ? `<section class="school" style="--c:#d765e0"><div ${attr("blip:base",b.name)}>${ic("blip")}<div><h2>${esc(b.name)}</h2><p>${esc(b.desc)} Ready again in ${b.cd} s. Buy these upgrades at the tutor.</p></div></div>
    <div class="spells">${fig(picture("blip"),"Aiming Blip")}${fig(picture("tutor"), "At the tutor")}</div><div class="ups">${b.ups.map(up).join("")}</div></section>` : ""}
    <h2>When magic meets magic</h2><p class="lead">Mix your spells with a friend’s.</p><div class="ups">${G.reactions.map(r => `<div class="row" ${attr("reaction:"+r.id,r.name)}>${ic(r.icon)}<div><h3>${esc(r.name)}</h3><span class="meta">${esc(cap(r.a))} + ${esc(r.b.replaceAll("_", " "))}</span><p>${esc(r.desc)}</p></div></div>`).join("")}</div>
    <h2>Effects on zombies</h2><div class="ups">${G.statuses.map(s => `<div class="row" ${attr("status:"+s.id,s.name)}>${ic(s.icon)}<div><h3>${esc(s.name)}</h3><p>${esc(s.desc)}</p></div></div>`).join("")}</div>`;
}
function glowsPage() {
  const list = G.glows.filter(g => (st.rar === "all" || g.rarity === st.rar) && (st.gkind === "all" || g.kind === st.gkind)
    && (st.forSpell === "all" || g.spell === st.forSpell || (st.forSpell === "cards" && g.requires?.weapon === "cards")));
  const odds = tiers.map(t => `${G.glow.odds[t]}% ${cap(t)}`).join(", ");
  view.innerHTML = `<h1>${G.glows.length} glow-ups</h1>
    <p class="lead">Every ${G.glow.every} rounds pick from ${G.glow.cards} cards. The team rolls the same tier. Starting odds are ${odds}. They shift as you play.</p>
    <p>Only spells you carry get their own cards. They get ${G.glow.spell_weight}× the usual draw weight.</p>
    ${chips("rar", [["all", "All"], ...tiers.map(k => [k, cap(k)])], st.rar)}
    ${chips("gkind", [["all", "Every kind"], ...Object.entries(kinds)], st.gkind)}
    <label class="choose">Cards for <select id="forSpell"><option value="all">Any gear</option>${[by("weapons","cards"), ...G.spells].map(s => `<option value="${s.id}" ${st.forSpell === s.id ? "selected" : ""}>${esc(s.name)}</option>`).join("")}</select> ${list.length} shown</label>
    <div class="grid wide">${list.map(glow).join("")}</div>`;
  $("#forSpell").onchange = e => { st.forSpell = e.target.value; st.gkind = "all"; glowsPage(); decorate(view); };
}
const timed = d => d.secs ? `${d.secs} s` : "Until the round ends";
const drinks = () => `<div class="grid">${G.drinks.map(d => card("drink:" + d.id, d.name, pose("prop_drink_" + d.id), `<b>${timed(d)}</b><p>${esc(d.desc)}</p>`, `<span class="tag" style="background:${d.color}">${cost(d.cost)}</span>`)).join("")}</div>`;
function drink(id) {
  const d = by("drinks", id);
  info(d.name, `${cost(d.cost)} · ${timed(d)}. ${d.desc}`, "prop_drink_" + id, d.flavor);
}
function stationsPage() {
  const entries = ids => `<div class="grid wide">${ids.map(id => {
    const [group, , name, desc, model, price] = THING[id];
    const tag = [group === "rides" && featureRoom(id), price && cost(price)].filter(Boolean).join(" · ");
    return card("feature:" + id, name, by("play", id) ? `<img loading="lazy" src="${picture(id)}" alt="">` : pose(model),
      `<p>${esc(desc)}</p>`, tag ? `<span class="meta">${esc(tag)}</span>` : "", "place");
  }).join("")}</div>`;
  view.innerHTML = `<h1>Rides and stations</h1><p class="lead">At the resort, switch on the power and head to the Pump Room. The wheels there feed the wave and the steam.</p>
    <h2>At the resort</h2>${entries(["wave", "steam", "blue", "boiler", "big_slide", "diving_board", "lazy_river", "slots", "bar"])}
    <h2>On every map</h2><p class="lead">Look at what you want and press ${keys.interact}. Find spells at <a href="#magic">school altars</a> and perks at <a href="#perks">snack stalls</a>.</p>
    ${entries(["case", "box", "bench", "machine", "tutor", "power", "goose", "toilet", "shrine", "dial", "portal"])}`;
}
const cardKinds = { small:"Small creature", big:"Big creature", trap:"Trap", trick:"Trick", page:"Page" };
const cardCount = G.cards.reduce((sum, c) => sum + c.count, 0);
const deck = by("weapons", "cards");
const deckText = `${cardCount} cards. Aim to cycle through your hand of ${G.deck.hand}. Fire to play the front card. Draw again after ${G.deck.draw} s. Overdraft lets you hold up to ${G.deck.max_hand}. Ammo can’t refill it. When you run out, the tray breaks unless you have Heart of the Cards.`;
const deckFind = `Find it in a Claw Machine or a slot machine jackpot. Each gun roll has a ${num(100 / G.deck.odds)}% chance (one in ${num(G.deck.odds)}). Everyone can find their own, one each.`;
const washed = `${deck.pap_name} makes creatures stronger and traps wider, and lets you hold ${G.deck.hand2} cards. The card count stays the same.`;
function deckCard(c) {
  return `<div class="row" ${attr("card:"+c.id,c.name)}>${ic(c.icon)}<div><h3>${esc(c.page || c.name)}</h3><span class="meta">${cardKinds[c.kind]} · ×${c.count}</span><p>${esc(c.desc)}</p><p class="fl">${esc(c.flavor)}</p></div></div>`;
}
function cratePlaces() {
  return `<ul>${Object.values(G.maps).map(m => `<li><b>${esc(m.name)}</b> · ${m.variants.find(v => v.id === "luggage").options.map(o => esc(m.rooms[o.id].name)).join(", ")}</li>`).join("")}</ul>`;
}
function loot() {
  return ["knives","gloves"].map(t => `<h2>${cap(t)}</h2><div class="grid">${G[t].map(k =>
    card(t + ":" + k.id, k.name, pose("arm_" + k.id), `<p>${esc(k.desc)}</p>`, `<span class="tag" style="background:${LOOT[k.rarity]}">${crate[t][k.id] ? RARE[k.rarity] : "Start with this"}</span>`)).join("")}</div>`).join("");
}
function gear(t, id) {
  const k = by(t, id);
  info(k.name, `${crate[t][id] ? "From the crate." : "Standard gear."} ${k.desc}${k.dmg ? ` ${k.dmg} damage · ${k.range} m reach · ${k.cooldown} s per swing.` : ""}`, "arm_" + id, k.flavor);
}
function toysPage() {
  const cards = G.cards.filter(c => st.cardKind === "all" || c.kind === st.cardKind);
  view.innerHTML = `<h1>${esc(deck.name)}</h1><p class="lead">${deckFind}</p>
    <div class="deck-intro" ${attr("weapon:cards",deck.name)}><figure><video src="${G.clips.cards}" poster="${picture("deck")}" muted controls playsinline preload="metadata"></video><figcaption>The Lunch Tray</figcaption></figure><div><p>${deckText}</p>
    <p>Creatures fight for you. Traps wait for a step. Tricks work right away. If you lack the small creatures for a big one, it usually goes to the bottom of the deck.</p>
    <p>Pages file themselves. Collect all ${by("cards", "rent").count} and The Landlord hits the whole map.</p><p>${washed}</p><p>${esc(G.sigs.cards.name)} · ${esc(G.sigs.cards.desc)}</p></div></div>
    <h2>In the deck</h2>${chips("cardKind", [["all", "All"], ...Object.entries(cardKinds)], st.cardKind)}
    <div class="ups">${cards.map(deckCard).join("")}</div>
    <h2>Deck glow-ups</h2><p class="lead">Only offered while you carry the deck.</p><div class="spells">${G.glows.filter(g => g.requires?.weapon === deck.id).map(glow).join("")}</div>
    <h2 ${attr("feature:case",crate.name)}>Crate · ${esc(crate.name)}</h2><p class="lead">${cost(crate.cost)} a roll. ${odds}. Look for a plain green crate. It moves between runs.</p>
    ${cratePlaces()}<details><summary>Guns in the crate</summary><div class="chips">${Object.keys(crate.guns).map(id => `<button data-open="weapon:${id}">${esc(by("weapons", id).name)}</button>`).join("")}</div></details>${loot()}
    <h2>More toys</h2><div class="grid wide">${["shield", "violet"].map(id => {const w = by("weapons",id); return card("weapon:" + id,w.name,pose("gun_" + id),`<p>${esc(w.desc)}</p>`);}).join("")}
    ${card("gum:gum", by("powerups","gum").name, pose("prop_pickup_gum"), `<p>${esc(by("powerups","gum").desc)}</p>`)}</div>`;
}
const bossPics = {llama:["char_llama"], boss:["char_boss1","char_boss2","char_boss3"], heart:["char_heart"]};
function enemy(z, map) {
  const models = bossPics[z.id] || [G.maps[map].bodies[z.id]];
  return `<article class="card" ${attr("enemy:"+z.id,z.name)}><div class="pic tall">${models.map(pose).join("")}</div><div class="txt"><h3>${esc(z.name)}</h3>
    <span class="meta">${bossPics[z.id] ? "Own health bar" : `${z.hp}× health`}${z.speed ? ` · ${z.speed} m/s · hits for ${z.dmg}` : ""}</span>
    <p>${esc(z.desc)}</p><p class="fl">${esc(z.flavor)}</p></div></article>`;
}
function enemiesPage() {
  const map = G.maps[st.cast];
  view.innerHTML = `<h1>Enemies</h1><p class="lead">Each map has its own crowd. Health is relative to a Shambler and grows each round.</p>
    ${chips("cast", Object.entries(G.maps).map(([id,m]) => [id,esc(m.name)]), st.cast)}
    <div class="grid cast">${G.zombies.filter(z => map.bodies[z.id]).map(z => enemy(z,st.cast)).join("")}</div>
    <h2>Bosses and the heart</h2><div class="grid wide">${G.zombies.filter(z => bossPics[z.id]).map(z => enemy(z, st.cast)).join("")}</div>
    <h2>The way to the boss</h2><ol>${G.quest.map((q,i) => `<li class="subject" ${attr("quest:step_"+(i+1),q)}>${esc(q)}</li>`).join("")}</ol>`;
}
function darkPage() {
  view.innerHTML = `<h1>Lights down</h1><p class="lead">Choose the darker look in the dev panel under Look. It only changes your view. Tap either button to compare the same room in the game.</p>
    <div class="pics duo">${G.rooms.filter(r => r.dark).map(r => {
      const name = G.maps[r.map].rooms[r.room].name, dark = `room/dark_${r.file}.webp`;
      return `<figure ${attr("picture:"+dark,name)}><button data-big="${dark}" data-name="${esc(name)}"><img loading="lazy" src="${dark}" alt="${esc(name)}"></button><figcaption>${esc(name)}</figcaption>
        <div class="chips" data-swap="${r.file}"><button data-v="${dark}" aria-pressed="true">Darker</button><button data-v="room/${r.map}_${r.file}.webp" aria-pressed="false">Standard</button></div></figure>`;
    }).join("")}</div>`;
}

// ---- review sections
const groupsOf = list => [...new Set(list.map(x => x.group))];
const filters = {effects:{}, sounds:{}, copy:{}};
let section, visible, pageSize, moreObserver, groupRows, matches;
const reads = new Set();
try { for (const id of JSON.parse(localStorage.getItem("explorer.read") || "[]")) reads.add(id); } catch {}
const kindOf = {effects:"effect", sounds:"sound", copy:"copy"};
const refOf = x => kindOf[section] + ":" + x.id;
const attr = (ref, title) => `data-ref="${esc(ref)}" data-title="${esc(title)}"`;
const flashNotice = x => x.flash?.ok === false ? `<strong class="flash">Flashing lights · up to ${num(x.flash.per_s)} flashes per second</strong>` : "";
const noteButton = () => online ? `<button class="note" aria-label="Comment" title="Comment">${ic("chat")}</button>` : "";
function library(id) {
  section = id;
  const f = filters[id], list = G[id], label = PAGES[id][0];
  groupRows = new Map(groupsOf(list).map(g => [g, list.filter(x => x.group === g)]));
  view.innerHTML = `<div class="libraryTitle"><h1>${label}</h1><span id="count"></span></div>
  <div class="filter"><input type="search" id="filter" placeholder="Search ${label.toLowerCase()}" aria-label="Search ${label}" value="${esc(f.q)}">
  <select id="groups" aria-label="Group"></select>
  ${id === "copy" ? `<label><input type="checkbox" id="changed" ${f.changed ? "checked" : ""}> Changed by the review</label>` : ""}
  ${id === "sounds" ? `<select id="usage" aria-label="Usage"><option value="">All sounds</option><option value="used">Used in the game</option><option value="unused">Unused</option></select>` : ""}</div>
  ${id === "sounds" ? audioControls() : ""}<div id="results"></div><div id="more"></div>`;
  groupMenu();
  $("#groups").onchange = e => { f.group = e.target.value; refresh(); };
  $("#filter").oninput = e => { f.q = e.target.value; refresh(); };
  if ($("#changed")) $("#changed").onchange = e => { f.changed = e.target.checked; refresh(); };
  if ($("#usage")) {
    $("#usage").value = f.usage || "";
    $("#usage").onchange = e => { f.usage = e.target.value; refresh(); };
    bindAudio();
  }
  refresh();
}
function progress(items) {
  return items.reduce((n, x) => n + reads.has(x.id), 0) + " / " + items.length + " read";
}
function groupMenu() {
  $("#groups").innerHTML = '<option value="">All groups</option>' + [...groupRows].map(([g, rows]) =>
    `<option value="${esc(g)}">${esc(g)} · ${section === "copy" ? progress(rows) : rows.length}</option>`).join("");
  $("#groups").value = filters[section].group || "";
}
function refresh() {
  stopSounds();
  const f = filters[section], words = (f.q || "").toLowerCase().trim().split(/\s+/);
  visible = [...groupRows].flatMap(([g, rows]) => f.group && g !== f.group ? [] : rows.filter(x =>
    (!f.changed || x.change) && (!f.usage || x.used === (f.usage === "used")) &&
    words.every(w => [x.id, x.name, x.group, x.when, x.text, x.preview, x.change?.before, x.change?.after, x.sounds].join(" ").toLowerCase().includes(w))));
  matches = new Map();
  for (const x of visible) {
    if (!matches.has(x.group)) matches.set(x.group, []);
    matches.get(x.group).push(x);
  }
  $("#results").innerHTML = visible.length ? "" : "<p class='lead'>No matches in this group.</p>";
  pageSize = 0;
  moreObserver?.disconnect();
  moreObserver = new IntersectionObserver(entries => { if (entries[0].isIntersecting) renderMore(); }, {rootMargin:"900px"});
  renderMore();
  counts();
}
function counts() {
  $("#count").textContent = section === "copy" ? progress(visible) : visible.length + " of " + G[section].length;
  for (const label of view.querySelectorAll("[data-progress]")) label.textContent = progress(matches.get(label.dataset.progress));
}
function renderMore() {
  moreObserver.unobserve($("#more"));
  const draw = {effects:effectRow, sounds:soundRow, copy:copyRow}[section], results = $("#results");
  const end = Math.min(visible.length, pageSize + 96);
  while (pageSize < end) {
    const group = visible[pageSize].group, start = pageSize;
    if (!start || visible[start-1].group !== group) {
      results.insertAdjacentHTML("beforeend", `<div class="groupTitle"><h2>${esc(group)}</h2>
        ${section === "sounds" ? `<button data-playgroup="${esc(group)}">▶ Play group</button>` :
          section === "copy" ? `<span data-progress="${esc(group)}">${progress(matches.get(group))}</span>` : ""}</div><div class="list ${section}"></div>`);
    }
    while (pageSize < end && visible[pageSize].group === group) pageSize++;
    results.lastElementChild.insertAdjacentHTML("beforeend", visible.slice(start, pageSize).map(draw).join(""));
  }
  if (pageSize < visible.length) moreObserver.observe($("#more"));
}
function locate(section, id, push = true) {
  const row = by(section, id);
  if (!row) return;
  filters[section] = {group:row.group};
  if (sheet.open) sheet.close();
  if (push) history.pushState(null, "", "#" + kindOf[section] + ":" + encodeURIComponent(id));
  go(section);
  while (pageSize <= visible.indexOf(row)) renderMore();
  const el = view.querySelector(`[data-ref="${CSS.escape(refOf(row))}"]`);
  el?.scrollIntoView({block:"center"});
  el?.classList.add("target");
  if (section === "effects") large(row.id);
}
const marked = text => esc(text).replace(/\{[^{}]+\}|%[dsf]/g, p => `<mark>${p}</mark>`);
function copyRow(x) {
  const c = x.change;
  return `<article ${attr(refOf(x), x.id)} class="line">
    <label title="Read"><input type="checkbox" data-read="${esc(x.id)}" aria-label="Read" ${reads.has(x.id) ? "checked" : ""}></label>
    <div><small>${esc(x.id)}</small>${c ? `<div class="comparison"><p class="before"><b>Before</b> ${marked(c.before)}</p><p><b>After</b> ${marked(c.after)}</p></div>
      ${x.text !== c.after ? `<p><b>In game</b> ${marked(x.text)}</p>` : ""}${c.why ? `<small>${esc(c.why)}</small>` : ""}` : `<p>${marked(x.text)}</p>`}${x.preview ? `<small>In play · ${esc(x.preview)}</small>` : ""}</div>${noteButton()}</article>`;
}
view.addEventListener("change", e => {
  const id = e.target.dataset.read;
  if (!id) return;
  if (e.target.checked) reads.add(id); else reads.delete(id);
  counts(); groupMenu();
  try { localStorage.setItem("explorer.read", JSON.stringify([...reads])); } catch { $("#count").textContent = "Read marks cannot be saved in this browser."; }
});

// ---- effects
let film, dark = false, slow = false, loop = true, muted = false, touchStart;
function effectRow(x) {
  return `<article class="effect" ${attr(refOf(x), x.name)}>
    <button class="poster" data-film="${esc(x.id)}" aria-label="View ${esc(x.name)}">
    ${x.poster ? `<img loading="lazy" src="${esc(x.poster)}" alt="">` : ""}
    <span>${x.clip || x.dark ? "▶" : "Clip pending"}</span></button>
    <div class="caption">${noteButton()}<h3>${esc(x.name)}</h3>${flashNotice(x)}<p>${esc(x.when)}</p>
    ${x.dark && x.clip ? '<small>Normal and dark</small>' : ""}</div></article>`;
}
function large(id) {
  film = by("effects", id);
  const x = film, pos = visible.indexOf(x);
  const toggle = (k, label, on) => `<button data-filmset="${k}" aria-pressed="${on}">${label}</button>`;
  const src = (dark && x.dark) || x.clip || x.dark;
  show(`<div class="film" ${attr("effect:" + id, x.name)}><h2>${esc(x.name)}</h2><p>${esc(x.when)}</p>${flashNotice(x)}
    ${src ? `<video src="${esc(src)}" ${x.poster ? `poster="${esc(x.poster)}"` : ""} playsinline controls ${muted ? "muted" : ""} ${loop ? "loop" : ""}></video>` : "<p>Clip pending.</p>"}
    <div class="chips filmNav"><button data-move="-1">‹ Previous</button><span>${pos+1} / ${visible.length}</span><button data-move="1">Next ›</button>${noteButton()}</div>
    <div class="chips playback">${x.dark && x.clip ? toggle("normal","Normal",!dark)+toggle("dark","Dark",dark) : ""}
    ${toggle("speed","Half speed",slow)}${toggle("loop","Loop",loop)}${toggle("sound","Sound",!muted)}</div>
    <div class="chips soundLinks">${(x.sounds || []).map(k => by("sounds", k) ? `<button data-listen="${esc(k)}">${ic("speaker")}${esc(by("sounds", k).name)}</button>` : "").join("")}</div></div>`);
  const v = body.querySelector("video");
  if (v) {
    v.playbackRate = slow ? 0.5 : 1;
    v.onvolumechange = () => { muted = v.muted; $('[data-filmset=sound]')?.setAttribute("aria-pressed", !muted); };
    if (x.flash?.ok !== false) v.play().catch(() => {});
  }
}
function moveFilm(n) { large(visible[(visible.indexOf(film)+n+visible.length)%visible.length].id); }
sheet.addEventListener("keydown", e => {
  if (!body.querySelector(".film") || !["ArrowRight","ArrowLeft"].includes(e.key)) return;
  e.preventDefault(); moveFilm(e.key === "ArrowLeft" ? -1 : 1);
});
sheet.addEventListener("touchstart", e => { touchStart = e.touches[0]; }, {passive:true});
sheet.addEventListener("touchend", e => {
  if (!touchStart || !body.querySelector(".film")) return;
  const dx = e.changedTouches[0].clientX-touchStart.clientX, dy = e.changedTouches[0].clientY-touchStart.clientY;
  if (Math.abs(dx) > Math.max(60, Math.abs(dy)*2)) moveFilm(dx > 0 ? -1 : 1);
  touchStart = null;
});
function filmSetting(k, b) {
  const v = body.querySelector("video");
  if (!v) return;
  if (k === "dark" || k === "normal") {
    dark = k === "dark";
    const at = v.currentTime, play = !v.paused;
    v.src = dark ? film.dark : film.clip;
    v.onloadedmetadata = () => { v.currentTime = at; v.playbackRate = slow ? 0.5 : 1; if (play) v.play().catch(() => {}); };
    for (const key of ["dark","normal"]) body.querySelector(`[data-filmset=${key}]`).setAttribute("aria-pressed", key === k);
    body.querySelector(".film").dataset.title = film.name + (dark ? " (dark)" : " (normal)");
  } else {
    if (k === "loop") v.loop = loop = !loop;
    if (k === "speed") v.playbackRate = (slow = !slow) ? 0.5 : 1;
    if (k === "sound") v.muted = muted = !muted;
    b.setAttribute("aria-pressed", {loop, speed:slow, sound:!muted}[k]);
  }
}

// ---- sound browser. Web Audio keeps loop boundaries and pitch changes sample based.
let context, master, volume = .7, gameMix = true, solo = true, queue = [], timer;
const voices = new Map(), lastVariant = new Map();
function audioControls() {
  return `<div class="audioBar"><div class="chips"><button id="mix" aria-pressed="${gameMix}">As in the game</button><button id="raw" aria-pressed="${!gameMix}">Raw</button>
    <label><input id="solo" type="checkbox" ${solo ? "checked" : ""}> One at a time</label>
    <label>Volume <input type="range" id="volume" min="0" max="100" value="${volume*100}"></label></div></div>
    <div id="now" hidden><span role="status"></span><button id="skip">Next</button><button id="stop">Stop</button></div>`;
}
function soundRow(x) {
  return `<article class="line sound" ${attr(refOf(x), x.name)}>
    <button class="play" data-sound="${esc(x.id)}" aria-label="Play ${esc(x.name)}">▶</button>
    <div><h3>${esc(x.name)}</h3><p>${esc(x.when)}</p>
    <small>${x.used ? "" : "Unused · "}${x.loop ? "Loop · " : ""}${esc(x.id)}</small>
    ${x.files.length > 1 ? `<div class="variants">${x.files.map((_, i) => `<button aria-label="Play variant ${i+1}" data-sound="${esc(x.id)}" data-variant="${i}">${i+1}</button>`).join("")}</div>` : ""}</div>${noteButton()}</article>`;
}
function bindAudio() {
  $("#mix").onclick = $("#raw").onclick = e => {
    gameMix = e.currentTarget.id === "mix";
    $("#mix").setAttribute("aria-pressed", gameMix); $("#raw").setAttribute("aria-pressed", !gameMix);
    for (const voice of voices.values()) tune(voice);
  };
  $("#solo").onchange = e => { solo = e.target.checked; if (solo) stopSounds(); };
  $("#volume").oninput = e => { volume = e.target.value / 100; if (master) master.gain.value = volume;
    for (const voice of voices.values()) if (voice.audio) tune(voice); };
  $("#stop").onclick = () => stopSounds();
  $("#skip").onclick = () => nextSound();
}
function tune(v) {
  const gain = gameMix ? 10 ** ((v.row.volume + v.trim)/20) : 1, rate = gameMix ? v.rate : 1;
  if (v.audio) {
    v.audio.volume = Math.min(1, volume * gain); v.audio.preservesPitch = false; v.audio.playbackRate = rate;
  } else if (v.source) {
    v.gain.gain.value = gain; v.source.playbackRate.value = rate;
  }
}
function playing(error = "") {
  if (!$("#now")) return;
  $("#now").hidden = !voices.size && !error && !queue.length;
  $("#skip").hidden = !queue.length;
  $("#now span").textContent = error || [...voices.values()].map(v => v.row.name + (v.row.files.length > 1 ? " · " + (v.i+1) : "")).join(", ");
  for (const b of view.querySelectorAll(".sound .play")) {
    const voice = voices.get(b.dataset.sound);
    b.textContent = voice ? "■" : "▶";
    b.setAttribute("aria-label", (voice ? "Stop " : "Play ") + b.nextElementSibling.querySelector("h3").textContent);
    b.closest(".sound").classList.toggle("active", !!voice);
    b.closest(".sound").querySelectorAll("[data-variant]").forEach(el => el.setAttribute("aria-pressed", +el.dataset.variant === voice?.i));
  }
}
function stopSounds(only) {
  clearTimeout(timer); queue = [];
  for (const [id, voice] of voices) {
    if (only && only !== id) continue;
    voices.delete(id); voice.audio?.pause(); voice.source?.stop();
  }
  playing();
}
function nextSound() {
  const rest = queue.slice(1), next = queue[0];
  stopSounds();
  queue = rest;
  if (next) playSound(next, undefined, true);
}
async function playSound(row, pick, auto = false) {
  const id = row.id;
  if (!auto) {
    const pause = voices.has(id) && pick === undefined;
    stopSounds(solo || queue.length || !$("#skip")?.hidden ? undefined : id);
    if (pause) return;
  }
  const n = row.files.length, last = lastVariant.get(id);
  let i = pick === undefined ? Math.floor(Math.random()*n) : +pick;
  if (pick === undefined && n > 1 && i === last) i = (i + 1 + Math.floor(Math.random()*(n-1))) % n;
  lastVariant.set(id,i);
  const v = {row, i, trim:row.loop ? 0 : Math.random()*2-1.2, rate:row.pitch[0]+Math.random()*(row.pitch[1]-row.pitch[0])};
  voices.set(id,v); playing();
  const end = error => {
    if (voices.get(id) !== v) return;
    voices.delete(id); playing(error);
    if (auto && queue.length) timer = setTimeout(nextSound, 240);
  };
  try {
    if (!row.files[i]) throw Error();
    if (location.protocol === "file:") {
      v.audio = new Audio(row.files[i]); v.audio.loop = row.loop && !auto; tune(v);
      v.audio.onended = () => end(); await v.audio.play();
    } else {
      if (!context) {
        context = new (window.AudioContext || window.webkitAudioContext)();
        master = context.createGain(); master.gain.value = volume; master.connect(context.destination);
      }
      await context.resume();
      const result = await fetch(row.files[i]);
      if (!result.ok) throw Error();
      if (voices.get(id) !== v) return;
      const buffer = await context.decodeAudioData(await result.arrayBuffer());
      if (voices.get(id) !== v) return;
      v.source = context.createBufferSource(); v.source.buffer = buffer;
      v.gain = context.createGain(); v.source.connect(v.gain); v.gain.connect(master);
      v.source.loop = row.loop && !auto; tune(v);
      v.source.onended = () => { v.gain.disconnect(); end(); }; v.source.start();
    }
  } catch { end("Could not play " + row.name); }
}
document.addEventListener("click", e => {
  const b = e.target.closest("button");
  if (!b) return;
  const d = b.dataset;
  if (d.film) large(d.film);
  if (d.move) moveFilm(+d.move);
  if (d.filmset) filmSetting(d.filmset, b);
  if (d.listen) locate("sounds", d.listen);
  if (d.sound) playSound(by("sounds", d.sound), d.variant);
  if (d.playgroup) { queue = [...matches.get(d.playgroup)]; nextSound(); }
});

// ---- comments. No controls on a static copy.
let online = false, notes = [], pointing = false, draft, saving, sending = false, savedWords;
const dock = $("#review"), editor = $("#editor"), input = $("#editor textarea");
const pageId = () => $("#tabs [aria-current]")?.hash.slice(1) || "map";
const pendingKey = "explorer.unsaved";
const drafts = () => notes.filter(n => n.state === "draft");
function labelItem(el, ref, title) {
  el.dataset.ref = ref;
  el.dataset.title = title;
}
function decorate(root) {
  if (!online) return;
  for (const card of root.querySelectorAll("button.card")) {
    if (card.parentElement.classList.contains("withNote")) continue;
    const wrap = document.createElement("div");
    wrap.className = "withNote"; card.replaceWith(wrap); wrap.append(card);
    labelItem(wrap, card.dataset.open, card.querySelector("h3").textContent);
  }
  for (const el of root.querySelectorAll("[data-ref]")) {
    if (el.matches(".effect,.line,.film") || el.querySelector(":scope > .note")) continue;
    el.insertAdjacentHTML("beforeend", noteButton());
  }
  if (root === body) {
    body.insertAdjacentHTML("beforeend", '<button id="pickDetail">Comment on a detail</button>');
    $("#pickDetail").onclick = () => { pointing = !pointing; drawNav(); };
  }
  const h = root.querySelector(root === view ? "h1" : "h2");
  if (!h || h.closest(".film") || h.querySelector(".note")) return;
  const name = h.textContent;
  const known = ["weapons","perks","drinks","knives","gloves","powerups","schools","zombies","cards","glows","mods","house","statuses","reactions"];
  const table = known.find(t => G[t].some(x => x.name === name || x.pap_name === name));
  const x = table && G[table].find(x => x.name === name || x.pap_name === name);
  const feature = Object.keys(THING).find(k => THING[k][2] === name);
  let ref = "page:" + pageId();
  if (root === view && pageId() === "map") ref = "map:" + st.map;
  if (root === body) ref = body.dataset.subject || (feature ? "feature:" + feature : x ?
    ({weapons:"weapon", perks:"perk", drinks:"drink", zombies:"enemy"}[table] || table) + ":" + x.id : "detail:" + name);
  labelItem(h, ref, name);
  h.insertAdjacentHTML("beforeend", noteButton());
}
function drawNav() {
  dock.hidden = !online;
  $("#send").hidden = !drafts().length;
  $("#send").disabled = sending;
  $("#send").textContent = sending ? "Sending…" : `Send ${drafts().length} comment${drafts().length === 1 ? "" : "s"}`;
  if ($("#pickDetail")) $("#pickDetail").textContent = pointing ? "Tap a detail or cancel" : "Comment on a detail";
  $("#point").setAttribute("aria-pressed", pointing);
  $("#point").textContent = pointing ? "Cancel" : "Comment here";
  $("#inbox").textContent = pointing ? "Tap anything" : "Comments";
  document.body.classList.toggle("pointing", pointing);
}
async function api(action, data) {
  const r = await fetch("/api/" + action, data ? {method:"POST", headers:{"Content-Type":"application/json"}, body:JSON.stringify(data), keepalive:true} : {cache:"no-store"});
  if (!r.ok) throw Error("Could not save");
  return r.json();
}
async function loadNotes() {
  notes = await api("comments");
  drawNav();
  if (pageId() === "comments") commentsPage();
}
function commentsPage() {
  const retries = [...new Set(notes.filter(n => n.batch && !n.notified).map(n => n.batch))];
  view.innerHTML = `<h1>Comments</h1><div class="chips"><button id="general">General comment</button><button id="refresh">Refresh</button></div>
    <p class="lead">Drafts are saved on this server. Send them together when you’re ready.</p>
    <p id="notice" role="status"></p>
    ${retries.map(batch => `<div class="warning">Comments saved, but the lead has not been woken. <button data-retry="${esc(batch)}">Retry</button></div>`).join("")}
    <div class="messages">${[...notes].reverse().map(n => `<article class="message">
      <div class="meta">${esc(cap(n.state))} · ${new Date(n.at).toLocaleString()}</div>
      <h3>${esc(n.title)}${n.clip_time != null ? " · " + num(n.clip_time) + " s" : ""}</h3>
      <small>${esc(n.ref)} · ${esc(n.page)}</small>
      ${n.from ? `<p><strong>From ${esc(n.from)}</strong></p>` : ""}
      ${/^(effect|sound|copy):/.test(n.ref) ? `<button class="jump" data-jump="${esc(n.id)}">View item</button>` : ""}<p>${esc(n.words)}</p>
      ${n.reply ? `<blockquote><b>Reply</b> ${esc(n.reply)}</blockquote>` : ""}
      ${n.state === "draft" ? `<button data-edit="${esc(n.id)}">Edit draft</button>` : ""}</article>`).join("") || "<p>No comments yet.</p>"}</div>`;
  $("#general").onclick = () => edit({ref:"general:game", title:"General comment"});
  $("#refresh").onclick = () => loadNotes().catch(reportFailure);
}
function reportFailure() {
  if ($("#notice")) $("#notice").textContent = "Could not reach the server. Refresh to check what was saved.";
}
function edit(n) {
  if (sending || editor.open) return;
  draft = {id:Array.from(crypto.getRandomValues(new Uint32Array(4))).join("-"), page:pageId(), words:"", ...n};
  $("#subject").textContent = draft.title + (draft.clip_time != null ? " · " + num(draft.clip_time) + " s" : "");
  input.value = savedWords = draft.words;
  $("#saved").textContent = n.id ? "Draft saved" : "Saved as you type";
  $("#remove").hidden = !n.id;
  $("#finish").textContent = n.id ? "Done" : "Cancel";
  editor.showModal(); input.focus();
}
function commentHere(target, picking) {
  const item = target.closest("[data-ref]") || (sheet.open ? body.querySelector("h2") : view.querySelector("h1"));
  const descriptor = target.closest("[data-item],[data-door],[data-shot],[aria-label]:not(dialog)");
  const info = picking ? (descriptor?.getAttribute("aria-label") || target.closest("button,a,summary,h2,h3,p,li")?.innerText || target.alt || target.innerText || target.tagName) : "";
  const n = {ref:item?.dataset.ref || "page:" + pageId(), title:item?.dataset.title || PAGES[pageId()][0]};
  if (item?.matches(".room") && pageId() === "map") n.title += " · " + M().name;
  if (n.ref.startsWith("enemy:") && !bossPics[n.ref.slice(6)]) n.title += " · " + G.maps[st.cast].name;
  if (n.ref.startsWith("copy:")) n.title += " · " + (by("copy", n.ref.slice(5))?.text || "").slice(0, 280);
  if (picking && info && n.title !== info) n.title = (n.title + " · " + info).slice(0,460);
  if (descriptor?.dataset.item) n.ref = "item:" + st.map + "." + descriptor.dataset.item;
  if (descriptor?.dataset.shot) n.ref = "photo:" + st.map + "." + descriptor.dataset.shot;
  if (descriptor?.dataset.door) n.ref = "door:" + st.map + "." + descriptor.dataset.door;
  const clip = target.closest("video") || item?.querySelector("video") || (sheet.open && item?.matches("h2") && body.querySelector("video"));
  if (clip) { clip.pause(); n.clip_time = clip.currentTime; }
  if (item?.classList.contains("film") && film.dark && !n.title.endsWith(")")) n.title += dark || !film.clip ? " (dark)" : " (normal)";
  if (item?.classList.contains("sound") && !picking && voices.has(n.ref.slice(6))) n.title += " · Variant " + (voices.get(n.ref.slice(6)).i+1);
  edit(n);
}
function backup(n) {
  try {
    if (n) localStorage.setItem(pendingKey, JSON.stringify(n));
    else localStorage.removeItem(pendingKey);
  } catch {}
}
async function saveDraft() {
  while (draft?.words.trim()) {
    const snapshot = {...draft};
    try {
      const result = await api("draft", snapshot);
      const i = notes.findIndex(n => n.id === result.id);
      if (i < 0) notes.push(result); else notes[i] = result;
      drawNav();
      if (draft.words === snapshot.words) {
        savedWords = snapshot.words; backup(null);
        $("#saved").textContent = "Draft saved";
        return true;
      }
    } catch {
      $("#saved").textContent = "Could not save. Check the connection and tap Done to retry.";
      return false;
    }
  }
  return true;
}
function flush() {
  if (!saving) saving = saveDraft().finally(() => { saving = null; });
  return saving;
}
input.oninput = () => {
  draft.words = input.value;
  $("#remove").hidden = false;
  $("#finish").textContent = "Done";
  if (!draft.words.trim()) { $("#saved").textContent = "Type a comment or delete this draft."; return; }
  $("#saved").textContent = "Saving…";
  backup(draft); flush();
};
async function finish(remove) {
  input.disabled = $("#finish").disabled = $("#remove").disabled = true;
  try {
    if (saving && !await saving && !remove) return;
    if (!remove && draft.words.trim() && savedWords !== draft.words && !await flush()) return;
    const exists = notes.some(n => n.id === draft.id);
    if (exists && !draft.words.trim() && !remove) {
      $("#saved").textContent = "Type a comment or delete this draft."; return;
    }
    if (remove && exists) {
      await api("delete", {id:draft.id});
      notes = notes.filter(n => n.id !== draft.id);
    }
    draft = null; backup(null); editor.close(); drawNav();
    if (pageId() === "comments") commentsPage();
  } catch { $("#saved").textContent = "Could not delete this draft. Try again."; }
  finally { input.disabled = $("#finish").disabled = $("#remove").disabled = false; }
}
editor.oncancel = e => { e.preventDefault(); finish(false); };
$("#finish").onclick = () => finish(false);
$("#remove").onclick = () => finish(true);
$("#point").onclick = () => { pointing = !pointing; drawNav(); };
async function send(batch) {
  if (sending) return;
  sending = true; drawNav();
  if (pageId() !== "comments") { history.pushState(null, "", "#comments"); go(); scrollTo(0,0); }
  try {
    const result = await (batch ? api("retry", {batch}) : api("send", {ids:drafts().map(n => n.id)}));
    await loadNotes();
    if (result.notified && $("#notice")) $("#notice").textContent = "Comments sent. The lead was notified.";
  } catch { await loadNotes().catch(() => {}); reportFailure(); }
  finally { sending = false; drawNav(); }
}
$("#send").onclick = () => send();
document.addEventListener("click", e => {
  if (!online || editor.open) return;
  const target = e.target, b = target.closest("button");
  if ((pointing && !target.closest("#review,#pickDetail,#shut")) || b?.matches(".note")) {
    e.preventDefault(); e.stopImmediatePropagation();
    commentHere(target, pointing); pointing = false; drawNav();
  } else if (b?.dataset.jump) {
    const n = notes.find(n => n.id === b.dataset.jump), [kind,id] = n.ref.split(":");
    if (kind === "effect") dark = n.title.endsWith("(dark)");
    locate({effect:"effects", sound:"sounds", copy:"copy"}[kind], id);
    const clip = body.querySelector(".film video");
    if (clip && n.clip_time != null) {
      clip.pause();
      clip.currentTime = n.clip_time;
    }
  } else if (b?.dataset.edit) edit(notes.find(n => n.id === b.dataset.edit));
  else if (b?.dataset.retry) send(b.dataset.retry);
}, true);
async function connect() {
  if (!/^https?:$/.test(location.protocol)) return;
  try {
    const head = await fetch(location.pathname, {method:"HEAD", cache:"no-store"});
    if (head.headers.get("X-Explorer") !== "comments") return;
    notes = await api("comments");
    online = true;
    PAGES.comments = ["Comments","chat",commentsPage];
    drawNav(); route();
    let pending;
    try { pending = JSON.parse(localStorage.getItem(pendingKey)); } catch {}
    if (pending && !notes.some(n => n.id === pending.id && n.state !== "draft")) {
      edit(pending); savedWords = ""; $("#saved").textContent = "Saving…"; flush();
    }
  } catch {}
}

// ---- pages
const card = (open, name, img, text, tag = "", cls = "", style = "") => `<button class="card ${cls}" data-open="${open}" style="${style}"><span class="pic">${img}</span><span class="txt"><h3>${esc(name)}</h3>${tag}${text}</span></button>`;
const im = m => has(m) ? pose(m) : "";
const PAGES = {
  map: ["Map", "map", mapPage],
  effects: ["Effects", "fire", () => library("effects")],
  sounds: ["Sounds", "speaker", () => library("sounds")],
  copy: ["Copy", "keyboard", () => library("copy")],
  weapons: ["Weapons", "gun_rifle", () => {
    const l = G.weapons.filter(w => st.tier === "all" || w.native === st.tier).sort((a, b) => TIERS.indexOf(a.native) - TIERS.indexOf(b.native));
    view.innerHTML = `<h1>${G.weapons.length} weapons</h1><p class="lead">Tap a weapon for stats, mods and where to get it. Raise its tier at the bench. Cheap guns have more mod slots.</p>
    ${chips("tier", [["all", "All"], ...G.tiers.filter(t => G.weapons.some(w => w.native === t.id)).map(t => [t.id, t.name])], st.tier)}
    <div class="grid">${l.map(w => { const t = by("tiers", w.native); return card("weapon:" + w.id, w.name, im("gun_" + w.id), `<p>${esc(w.desc)}</p>`, `<span class="tag" style="background:${t.color}">${t.name}</span>`); }).join("")}</div>
    <h2>Tiers</h2><p class="lead">The same pistol at each tier. Raising it costs points at a Tinker Bench. Bananas also needs an Emergency Banana.</p>
    <div class="grid">${G.tiers.map((t, i) => `<div class="card" ${attr("tier:"+t.id,t.name)}><span class="pic">${im("tier_pistol_" + i)}</span><span class="txt"><h3>${t.name}</h3><span class="tag" style="background:${t.color}">${t.damage}x damage</span><p>${t.mod_slots} mod slot${t.mod_slots > 1 ? "s" : ""}${t.price ? `, ${num(t.price)} points to reach` : ""}</p></span></div>`).join("")}</div>
    <p class="lead">Mod slots depend on the tier the gun was made for. Prices are for a rare gun, common ones pay less and epic ones more.</p>
    <h2>${G.mods.length} weapon mods</h2><div class="ups">${G.mods.map(m => `<div class="row" ${attr("mod:"+m.id,m.name)}>${ic(m.icon) || ic("gear")}<div><h3>${esc(m.name)}</h3><p>${esc(m.desc)}</p><p class="fl">${esc(m.flavor)}</p></div></div>`).join("")}</div>`; }],
  magic: ["Magic", "blip", magicPage],
  "glow-ups": ["Glow-ups", "glow", glowsPage],
  stations: ["Rides and stations", "dice", stationsPage],
  perks: ["Perks", "jug", () => { view.innerHTML = `<h1>${G.perks.length} perks</h1><p class="lead">Snack stalls sell permanent perks. You can hold ${E.perk_slots}. Bar drinks wear off. <a href="#drinks" data-drinks>Skip to drinks</a></p><div class="grid wide">${G.perks.map(p => card("perk:" + p.id, p.name, im("prop_perk_" + p.id), `<p>${esc(p.desc)}</p>`, `<span class="tag" style="background:${p.color}">${num(p.cost)} points</span>`)).join("")}</div>
    <h2 id="drinks">${G.drinks.length} bar drinks</h2><p class="lead">Short boosts from the rooftop bar. ${barText}</p>${drinks()}<h2>Power-ups</h2><p class="lead">Pick these up after a kill. Most help the whole team.</p><div class="ups">${G.powerups.map(p => `<div class="row" ${attr("powerup:"+p.id,p.name)}>${has("prop_pickup_" + p.id) ? `${pose("prop_pickup_" + p.id)}` : ic(p.icon)}<div><h3>${esc(p.name)}</h3>${p.dur ? `<span class="meta">${p.dur} s</span>` : ""}<p>${esc(p.desc)}</p><p class="fl">${esc(p.flavor)}</p></div></div>`).join("")}</div>`; }],
  enemies: ["Enemies", "zombie", enemiesPage],
  toys: ["Deck and gear", "gun_cards", toysPage],
  rules: ["Rules", "gear", rulesPage],
  pictures: ["Pictures", "screen", () => { view.innerHTML = `<h1>Pictures</h1><p class="lead">Straight from the game. Tap to enlarge. Find room views on the map.</p><div class="pics">${G.play.map(p => fig(p.img, p.name, p.desc)).join("")}</div>`; }],
  darker: ["Darker look", "moon", darkPage] };

// ---- rules and curves
const CURVE = { zombie_hp: ["Shambler health", "health"], count: ["Zombies per round", "zombies"], alive_cap: ["Alive at once", "zombies"], zombie_dmg: ["Damage they do", "times the starting damage"], boss_hp: ["Boss health per stage", "health"] }, PRE = [["casual", "#199e70"], ["normal", "#c98500"], ["overtime", "#d55181"]];
function rulesPage() {
  const players = Object.keys(G.curves.normal[st.curve]);
  const S = PRE.map(([p]) => G.curves[p][st.curve][st.players]), N = S[0].length;
  const rounds = S[0].map((_,i) => i + 1);
  const labels = rounds.filter(r => r === 1 || r % Math.ceil(N / 4) === 0);
  view.innerHTML = `<h1>Rules</h1><h2>How it gets harder</h2><p class="lead">One set of curves drives everything. The host picks the preset in the lobby. Move over the chart to read a round.</p>
  ${chips("curve", Object.entries(CURVE).map(([k, v]) => [k, v[0]]), st.curve)}${chips("players", players.map(n => [n, n === "1" ? "Alone" : `${n} players`]), st.players)}
  <div class="plot" ${attr("curve:"+st.curve,CURVE[st.curve][0])}><div class="key">${PRE.map(([p, c]) => `<span><b style="background:${c}"></b>${esc(G.curves[p].name)} <strong data-now="${p}"></strong></span>`).join("")}<span id="rnd" style="color:var(--soft)"></span></div><svg id="chart" role="img" aria-label="${CURVE[st.curve][0]} by round"></svg></div>
  <details><summary>Show as a table</summary><table><thead><tr><th>Round</th>${PRE.map(([p]) => `<th>${esc(G.curves[p].name)}</th>`).join("")}</tr></thead><tbody>${rounds.map(r => `<tr><td>${r}</td>${PRE.map(([p]) => `<td>${num(G.curves[p][st.curve][st.players][r - 1])}</td>`).join("")}</tr>`).join("")}</tbody></table></details>
  <h2>House rules</h2><p class="lead">These can roll with the layout or the host can pick them.</p><div class="ups">${G.house.map(h => `<div class="row" ${attr("rule:"+h.id,h.name)}>${ic(h.icon)}<div><h3>${esc(h.name)}</h3><p>${esc(h.desc)}</p></div></div>`).join("")}</div>
  <h2>How to play</h2><div class="where">${G.how.map(h => `<div class="room" ${attr("help:"+h.id,h.title)}><h3>${esc(h.title)}</h3><p>${esc(h.body)}</p></div>`).join("")}</div>`;
  const svg = $("#chart"); let at = Math.ceil(N / 2);
  const draw = () => { if (!svg.isConnected || !svg.clientWidth) return; const w = svg.clientWidth, h = 300, L = 52, R = 10, T = 14, B = 28, top = Math.max(...S.flat()) * 1.04, x = r => L + (r - 1) / (N - 1) * (w - L - R), y = v => T + (1 - v / top) * (h - T - B);
    const step = [1, 2, 2.5, 5, 10].map(k => k * 10 ** Math.floor(Math.log10(top / 4))).find(s => top / s <= 5), ticks = []; for (let v = 0; v <= top; v += step) ticks.push(v);
    const short = v => v >= 1e6 ? +(v / 1e6).toFixed(1) + "M" : v >= 1e3 ? +(v / 1e3).toFixed(1) + "k" : +v.toFixed(1);
    svg.innerHTML = ticks.map(v => `<line x1="${L}" x2="${w - R}" y1="${y(v)}" y2="${y(v)}" stroke="#43367c"/><text x="${L - 8}" y="${y(v) + 5}" text-anchor="end" fill="#c9bfe9" font-size="14">${short(v)}</text>`).join("") + labels.map(r => `<text x="${x(r)}" y="${h - 6}" text-anchor="middle" fill="#c9bfe9" font-size="14">${r}</text>`).join("") +
      `<line x1="${x(at)}" x2="${x(at)}" y1="${T}" y2="${h - B}" stroke="#c9bfe9"/>` + S.map((s, i) => `<polyline fill="none" stroke="${PRE[i][1]}" stroke-width="2.5" stroke-linejoin="round" points="${s.map((v, k) => `${x(k + 1).toFixed(1)},${y(v).toFixed(1)}`).join(" ")}"/>`).join("") + S.map((s, i) => `<circle cx="${x(at)}" cy="${y(s[at - 1])}" r="5" fill="${PRE[i][1]}" stroke="#241a4a" stroke-width="2"/>`).join("");
    PRE.forEach(([p], i) => $(`[data-now=${p}]`).textContent = num(S[i][at - 1])); $("#rnd").textContent = `in round ${at}`; };
  const move = e => { const r = svg.getBoundingClientRect(); at = Math.min(N, Math.max(1, Math.round((e.clientX - r.left - 52) / (r.width - 62) * (N - 1)) + 1)); draw(); };
  svg.addEventListener("pointermove", move); svg.addEventListener("pointerdown", move); new ResizeObserver(draw).observe(svg);
}

// ---- search
const INDEX = [
  ...G.weapons.map(w => [w, "Weapon", w.icon, () => weapon(w.id)]),
  ...G.perks.map(p => [p, "Perk", p.icon, () => perk(p.id)]),
  ...G.drinks.map(d => [d, "Bar drink", d.icon, () => drink(d.id)]),
  ...G.schools.map(s => [s, "School", s.icon, () => school(s.id)]),
  ...G.spells.map(s => [s, "Spell", s.icon, () => show(`<h2>${esc(by("schools", s.school).name)}</h2>${spell(s)}`)]),
  [G.blip, "Ability", "blip", () => feature("tutor")],
  ...G.blip.ups.map(u => [u, "Blip upgrade", u.icon, () => show(`<h2>Blip upgrade</h2>${up(u)}`)]),
  ...G.glows.map(g => [g, "Glow-up", g.icon, () => show(`<h2>Glow-up</h2>${glow(g)}`)]),
  ...G.cards.map(c => [{...c, name:c.page || c.name}, cardKinds[c.kind], c.icon, () => show(`<h2>${esc(deck.name)}</h2>${deckCard(c)}<p>${deckText}</p>`)]),
  ...[["mods", "Weapon mod"], ["powerups", "Power-up"], ["reactions", "Magic meets magic"], ["statuses", "Effect on zombies"], ["house", "House rule"]].flatMap(([t, n]) => G[t].map(x => [x, n, x.icon, () => info(x.name, x.desc, "", x.flavor)])),
  ...G.zombies.map(z => [z, "Enemy", z.icon, () => show(`<h2>${esc(z.name)}</h2>${bossPics[z.id] ? enemy(z) : `<div class="lineup">${Object.values(G.maps).map(m => `<div>${pose(m.bodies[z.id])}${esc(m.name)}</div>`).join("")}</div><p>${esc(z.desc)}</p>`}`)]),
  ...["knives","gloves"].flatMap(t => G[t].map(k => [k, t === "knives" ? "Knife" : "Gloves", k.icon, () => gear(t,k.id)])),
  ...Object.entries(THING).map(([id,t]) => [{ name: t[2], desc: t[3] }, "On the map", t[1], () => feature(id)]),
  ...Object.entries(G.maps).flatMap(([m, v]) => [{name:v.name,level:0,desc:v.desc}, ...Object.values(v.rooms).filter(r => !r.apart)].map(r => [{ name: r.name, desc: r.desc || v.name }, r.desc ? "Map" : "Room", "map", () => { st.map = m; st.level = r.level; location.hash === "#map" ? go() : location.hash = "map"; scrollTo(0, 0); }]))];

for (const [section, name, icon] of [["effects","Effect","fire"],["sounds","Sound","speaker"],["copy","Copy","keyboard"]]) {
  for (const x of G[section]) INDEX.push([{name:x.name || x.id, desc:x.text || x.when}, name, icon, () => locate(section, x.id)]);
}
const hits = $("#hits"), q = $("#q"); let found = [];
q.addEventListener("input", () => { const t = q.value.trim().toLowerCase(); hits.hidden = t.length < 2; if (hits.hidden) return;
  const seen = new Set(), rank = ([x]) => x.name.toLowerCase().startsWith(t) ? 0 : x.name.toLowerCase().includes(t) ? 1 : (x.pap_name || "").toLowerCase().includes(t) ? 2 : (x.desc || "").toLowerCase().includes(t) ? 3 : 9;
  found = INDEX.map(e => [rank(e), e]).filter(e => e[0] < 9).sort((a, b) => a[0] - b[0]).map(e => e[1]).filter(e => { const k = e[1] + e[0].name + e[0].desc; return !seen.has(k) && seen.add(k); }).slice(0, 40);
  hits.innerHTML = found.map((e, i) => `<button data-hit="${i}">${ic(e[2]) || ic("info")}<span><b>${esc(e[0].name)}</b><small>${e[1]}: ${esc(e[0].desc)}</small></span></button>`).join("") || "<p>Nothing by that name. Try a room, a weapon or a word like \"fire\".</p>"; });
const closeHits = () => { hits.hidden = true; };

// ---- clicks
document.addEventListener("click", e => {
  if (e.target.closest("[data-drinks]")) { e.preventDefault(); $("#drinks").scrollIntoView(); return; }
  const b = e.target.closest("button"); if (!e.target.closest("#hits,.find")) closeHits(); if (!b) return; const d = b.dataset;
  if (d.hit) { q.value = ""; q.blur(); closeHits(); return found[+d.hit][3](); }
  if (d.k) { st.kinds.has(d.k) ? st.kinds.delete(d.k) : st.kinds.add(d.k); const z = { ...zoom }, y = scrollY; mapPage(); decorate(view); fill(z); return scrollTo(0, y); }
  if (d.shot) return photo(d.shot);
  if (d.item) return thing(M().items.find(i => i.id === d.item)).open();
  if (d.door) { const x = M().doors.find(i => i.id === d.door), r = M().rooms; return info(`Door: ${x.label}`, `${num(x.cost)} points, opens for everybody. Between ${r[x.a]?.name || "?"} and ${r[x.b]?.name || "?"}.`, "", "", "door:"+st.map+"."+x.id); }
  if (d.page) { sheet.close(); location.hash = d.page; scrollTo(0,0); return; }
  if (d.open) {
    const [k, id] = d.open.split(":");
    if (k === "knives" || k === "gloves") return gear(k,id);
    if (k === "gum") { const g = by("powerups", id); return info(g.name, g.desc, "prop_pickup_gum", g.flavor); }
    return {weapon, perk, drink, feature}[k](id);
  }
  if (d.big) return show(`<h2>${esc(d.name)}</h2><img class="full" src="${b.querySelector("img").getAttribute("src")}" alt="">`, b.closest("figure").dataset.ref);
  const box = b.parentElement; if (d.v === undefined) return;
  if (box.dataset.swap) { box.querySelectorAll("button").forEach(x => x.setAttribute("aria-pressed", x === b)); box.closest("figure").querySelector("img").src = d.v; return; }
  if (box.dataset.w === "tier") return weapon(W.id, +d.v, W.up); if (box.dataset.w === "up") return weapon(W.id, W.tier, d.v === "1");
  const set = box.dataset.set; if (set) { st[set] = set === "level" ? +d.v : d.v; if (set === "map") st.level = 0; if (set === "gkind") st.forSpell = "all"; const y = scrollY, x = box.scrollLeft; go(pageId()); scrollTo(0, y); const n = view.querySelector(`[data-set=${set}]`); if (n) n.scrollLeft = x; }
});
$("#shut").addEventListener("click", () => sheet.close());
sheet.addEventListener("click", e => { if (e.target === sheet) sheet.close(); });
sheet.addEventListener("close", () => { if (!sheet.open) { body.innerHTML = ""; pointing = false; drawNav(); } });

const seen = new IntersectionObserver(entries => {
  for (const e of entries) {
    if (!e.isIntersecting) e.target.pause();
    else if (e.target.loop && !matchMedia("(prefers-reduced-motion:reduce)").matches) e.target.play().catch(() => {});
  }
}, { threshold: 0.5 });
const tabs = $("#tabs");
function go(id = location.hash.slice(1)) {
  if (!Object.hasOwn(PAGES, id)) id = "map";

  tabs.innerHTML = Object.entries(PAGES).map(([k, [n, i]]) => `<a href="#${k}" ${k === id ? 'aria-current="page"' : ""}>${ic(i)}${n}</a>`).join("");
  moreObserver?.disconnect(); stopSounds(); section = null;
  if (sheet.open) sheet.close();
  seen.disconnect(); PAGES[id][2]();
  if (!section && id !== "comments") decorate(view);
  if (id === "comments" && !sending) loadNotes().catch(reportFailure);
  view.querySelectorAll("video").forEach(v => seen.observe(v));
  const a = tabs.querySelector("[aria-current]"); tabs.scrollLeft = a.offsetLeft - tabs.clientWidth / 2 + a.clientWidth / 2;
}
// The same reference can be pasted into a link or found in a comment batch.
function route() {
  let ref = location.hash.slice(1);
  try { ref = decodeURIComponent(ref); } catch {}
  const [kind, id] = ref.split(":");
  const section = Object.keys(kindOf).find(k => kindOf[k] === kind);
  if (section && by(section, id)) return locate(section, id, false);
  scrollTo(0, 0);
  if (kind === "room" && id) {
    const [map, room] = id.split("."), row = G.maps[map]?.rooms?.[room];
    if (row && Object.hasOwn(G.maps, map) && Object.hasOwn(G.maps[map].rooms, room)) {
      st.map = map; st.level = row.level; go("map");
      view.querySelector(`[data-ref="${CSS.escape(ref)}"]`)?.scrollIntoView({block:"center"});
      return;
    }
  }
  if (kind === "weapon" && by("weapons",id)) { go("weapons"); return weapon(id); }
  if (kind === "spell" && by("spells",id)) {
    st.school = "all"; go("magic"); view.querySelector(`[data-ref="${CSS.escape(ref)}"]`)?.scrollIntoView({block:"center"}); return;
  }
  go();
}
addEventListener("hashchange", route);
route();
connect();
}

// Tests the built explorer at three widths and checks static mode. node tools/explorer/check.mjs [out dir]
import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { mkdirSync } from "node:fs";
import { createRequire } from "module";
const puppeteer = createRequire(new URL("../../../package.json", import.meta.url))("puppeteer-core");
const out = process.argv[2] || ".shots/explorer_check", disk = new URL("../../.builds/explorer/index.html", import.meta.url).href;
mkdirSync(out, { recursive: true });
const open = () => puppeteer.launch({ executablePath: "/usr/bin/google-chrome", headless: "new", args: ["--mute-audio","--autoplay-policy=no-user-gesture-required","--disable-background-timer-throttling","--disable-renderer-backgrounding"] });
setTimeout(() => { console.log("FAIL took over 60 s"); process.exit(2); }, 60000);
let bad = 0; const ok = (c, t) => { if (!c) { bad++; console.log("FAIL", t); } };
// The browser uses the real handler on a disposable loopback port. No production feedback is touched.
const fixture = spawn("python3", ["-u", "-c", String.raw`
import json, http.client, threading, sys, tempfile, runpy
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
sys.path.insert(0, 'tools/explorer')
import serve
class Hook(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def do_POST(self):
        message = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        if message['count'] == 1:
            assert message['message'] == serve.FRIEND_NOTICE
            assert json.loads(Path(message['file']).read_text())[0]['from'] == 'Iris (friend, not Sam)'
            calls.append('friend')
            self.send_response(204)
            self.end_headers()
            return
        assert set(message) == {'file','count'} and message['count'] == 2
        file = Path(message['file'])
        assert file.is_absolute() and file.parent == server.notes
        assert len(json.loads(file.read_text())) == 2
        calls.append(self.path)
        self.send_response(204 if self.path == '/accept' else 503)
        self.end_headers()
calls = []
with tempfile.TemporaryDirectory(dir='.shots') as root:
    server, hook = [ThreadingHTTPServer(('127.0.0.1', 0), h) for h in (serve.Handler, Hook)]
    server.notes = serve.NOTES = Path(root).resolve()/'notes'
    for s in [server,hook]:
        threading.Thread(target=s.serve_forever, daemon=True).start()
    host = '127.0.0.1:%s'%server.server_port
    def check(url, status, headers={}, post=False):
        c = http.client.HTTPConnection(host, timeout=4)
        c.request('POST' if post else 'GET',url, b'{}' if post else None, headers)
        r=c.getresponse()
        assert r.status == status,(r.status,status,url)
        return r.read()
    for url in ('/../project.godot','/%2e%2e%2fproject.godot','/.feedback/explorer_hook','/audio/','/%00','/map','/missing'):
        check(url,404)
    check('/',403,{'Host':'example.org'})
    check('/api/comments',403,{'Origin':'http://example.org'})
    check('/',200,{'Sec-Fetch-Site':'cross-site','Sec-Fetch-Mode':'navigate','Sec-Fetch-Dest':'document'}) # a link in a chat
    check('/api/comments',403,{'Sec-Fetch-Site':'cross-site','Sec-Fetch-Mode':'cors','Sec-Fetch-Dest':'empty'})
    check('/',403,{'Sec-Fetch-Site':'cross-site','Sec-Fetch-Mode':'navigate','Sec-Fetch-Dest':'iframe'})
    headers = {'Origin':'http://'+host,'Content-Type':'application/json'}
    for h,status in [({'Origin':'null'},403),({'Host':'test.invalid'},403),({'Content-Type':'text/plain'},415),({'Content-Length':'999999'},413)]:
        check('/api/draft',status,dict(headers,**h),True)
    check('/api/draft',403,{},True)
    check('/api/draft',400,headers,True)
    for pattern in ('clip/*.mp4','audio/*.wav'):
        path=next(serve.BUILD.glob(pattern))
        url='/'+str(path.relative_to(serve.BUILD))
        data=path.read_bytes()
        for span,expected in [('0-1',data[:2]),('-5',data[-5:]),('17-',data[17:]),('6-11',data[6:12])]:
            assert check(url,206,{'Range':'bytes='+span}) == expected
        check(url,416,{'Range':'bytes=8888888888-'})
    assert json.loads(check('/api/comments',200)) == []
    print('http://'+host+'/')
    for command in sys.stdin:
        action=command.strip()
        if action == 'exit': break
        if action == 'friend':
            def submit(facts,words):
                c=http.client.HTTPConnection(host, timeout=4)
                c.request('POST','/api/note',json.dumps(dict(note=facts,words=words)),
                          {'X-Dead-Silly':'feedback','Content-Type':'application/json'})
                r=c.getresponse()
                assert r.status == 200
                return json.loads(r.read())
            facts={'from':'Iris','id':'f'*32,'time':'2026-12-30 18:24:00'}
            text='<b>Suggestion</b>'
            assert 'id' in submit(facts,text)
            assert submit(facts,'Changed')['duplicate']
            assert submit(dict(facts,id='d'*32),text)['duplicate']
            old={'time':'2026-12-30 18:20:00'}
            serve.store(serve.NOTES/'known.json',[serve.fingerprint(old,'Copied')])
            assert submit(old,'Copied')['duplicate']
            assert calls.count('friend')==1
            rows=json.loads((serve.NOTES/'comments.json').read_text())
            assert len(rows)==3 and rows[-1]['from']=='Iris (friend, not Sam)'
            assert rows[-1]['notice']==serve.FRIEND_NOTICE
        elif action == 'reply':
            assert calls == ['/reject','/accept']
            rows=json.loads((serve.NOTES/'comments.json').read_text())
            assert len(rows)==2 and all(r['notified'] for r in rows)
            assert any(r.get('clip_time',0)>0 and r['ref'].startswith('effect:') for r in rows)
            sys.argv=['reply.py',rows[0]['id'],'--state','done','Fixed the timing.']
            runpy.run_path('tools/explorer/reply.py',run_name='__main__')
        else:
            (server.notes.parent/'explorer_hook').write_text('http://127.0.0.1:%s/%s'%(hook.server_port,action))
        print('ok')
`], {stdio:["pipe","pipe","inherit"]});
const lines = createInterface({input:fixture.stdout})[Symbol.asyncIterator]();
const url = (await lines.next()).value;
if (!url) throw Error("Explorer server fixture failed");
const command = async s => { fixture.stdin.write(s+"\n"); if ((await lines.next()).value !== "ok") throw Error("Fixture "+s); };
console.log("Range, Host, Origin, size, JSON and path checks passed");
const media = async p => {
  const result = await p.evaluate(async () => {
    if (GAME.sounds.length!==670 || GAME.sounds.some(x=>!x.when || !x.name || !x.files.length) ||
        GAME.effects.some(x=>!x.clip || !x.poster || x.sounds.some(id=>!GAME.sounds.some(sound=>sound.id===id))))
      throw Error("Missing sound, effect, poster or description");
    const images = [...["guns","chars","things"].map(m => "img/"+m+".webp"), ...GAME.rooms.map(r => "room/"+r.map+"_"+r.file+".webp"),
      ...GAME.rooms.filter(r => r.dark).map(r => "room/dark_"+r.file+".webp"), ...GAME.play.map(i => i.img),
      ...Object.entries(GAME.maps).flatMap(([id,m]) => [...new Set(Object.values(m.rooms).filter(r => !r.apart).map(r => r.level))].map(level => "map/"+id+"_"+level+".webp")),
      ...GAME.effects.map(x=>x.poster).filter(Boolean)];
    const videos = [...new Set([...Object.values(GAME.clips),...GAME.effects.flatMap(x => [x.clip,x.dark]).filter(Boolean)])];
    const audio = [...new Set(GAME.sounds.flatMap(x => x.files))], bad = [];
    const ctx = new AudioContext();
    await ctx.resume();
    async function pool(files, n, play) {
      let i=0;
      await Promise.all(Array.from({length:n},async () => {
        while(i<files.length) {
          const f=files[i++];
          try { await play(f); } catch(e) { bad.push(f+" "+e); }
        }
      }));
    }
    await Promise.all([
      pool(images,3,async f=>{const i=new Image();i.src=f;await i.decode();}),
      pool(audio,4,async f=>{
        const b=await ctx.decodeAudioData(await (await fetch(f)).arrayBuffer());
        if(!b.length) throw Error("empty");
        const node=ctx.createBufferSource(); node.buffer=b; node.connect(ctx.destination);
        await new Promise(r=>{node.onended=r;node.start(0,0,.005);});
      }),
      pool(videos,4,async f=>{
        const v=document.createElement("video"); v.muted=true; v.src=f;
        try {
          await v.play();
          await new Promise((resolve,reject)=>{
            const limit=setTimeout(()=>reject(Error("no frame")),4000);
            function check() {
              if (v.currentTime > 0 && v.readyState>=2 && v.getVideoPlaybackQuality().totalVideoFrames>0) {
                clearTimeout(limit); resolve();
              } else if (!v.paused) setTimeout(check,12);
            }
            check();
          });
          if(!v.videoWidth) throw Error("empty frame");
        } finally {v.pause();v.removeAttribute("src");v.load();}
      })
    ]);
    await ctx.close();
    return {bad,images:images.length,videos:videos.length,audio:audio.length};
  });
  ok(!result.bad.length && result.audio===903,"Media "+JSON.stringify(result));
  console.log("Chromium media",result);
};
async function feedback(p, visit, click, shot) {
  const wait = f => p.waitForFunction(f,{timeout:5000});
  const save = async text => {
    await p.waitForSelector("#editor[open]");
    await p.$eval("#editor textarea",(el,t)=>{el.value=t;el.dispatchEvent(new Event("input"));},text);
    await wait(()=>document.querySelector("#saved").textContent==="Draft saved");
  };
  await visit("weapons"); await click('[data-ref="weapon:ak"] .note');
  await save("A draft"); await p.reload(); await p.waitForSelector("#send:not([hidden])");
  await visit("comments"); await p.waitForSelector("[data-edit]"); await click("[data-edit]");
  await save("Edited after reload"); await click("#finish");
  await click("#general"); await save("This will be removed"); await click("#remove");
  await wait(()=>document.querySelectorAll(".message").length===1);
  await visit("map"); await click("#point"); await click("#view .lead");
  await p.waitForSelector("#editor[open]"); await click("#finish");
  await visit("effects"); await click("[data-film]"); await wait(()=>document.querySelector(".film video")?.currentTime>.15);
  await click(".film .note"); await save("Check the flash"); await shot("comment"); await click("#finish"); await click("#shut");
  await p.reload(); await wait(()=>document.querySelector("#send").innerText==="Send 2 comments");
  await click("#send");
  await wait(()=>document.querySelector(".warning")?.innerText.includes("not been woken")&&!document.querySelector("#send").disabled);
  await p.reload(); await p.waitForSelector("[data-retry]"); await command("reject"); await click("[data-retry]");
  await wait(()=>!document.querySelector("#send").disabled);
  ok(await p.$(".warning"),"failed hook has retry");
  await command("accept"); await click("[data-retry]");
  await wait(()=>document.querySelector("#notice").innerText.includes("notified"));
  await command("reply"); await p.reload(); await p.waitForSelector("blockquote");
  ok(await p.evaluate(()=>["Edited after reload","Fixed the timing.","Done","Sent"].every(t=>document.querySelector("#view").innerText.includes(t))),"sent and answered");
  await command("friend"); await p.reload(); await p.waitForSelector("blockquote");
  ok(await p.evaluate(()=>document.querySelector(".message").innerText.includes("Iris (friend, not Sam)") &&
    document.querySelector(".message").innerText.includes("<b>Suggestion</b>")),"friend attribution and literal markup");
  await shot("answered");
  await click("[data-jump]");
  await wait(()=>document.querySelector(".film video")?.currentTime>0);
  ok(await p.$eval(".film video",v=>v.paused),"comment jumps to paused frame");
  await click("#shut");
  console.log("Draft, reload, edit, delete, clip time, missing hook, failed hook, retry and reply passed");
}

const run = async ([name, width, height, touch]) => {
  const b = await open(), p = await b.newPage(); await p.setViewport({ width, height, deviceScaleFactor: touch ? 2 : 1, hasTouch: touch, isMobile: touch });
  p.on("pageerror", e => ok(0, name + " " + e.stack)); p.on("requestfailed", r => /ERR_ABORTED/.test(r.failure().errorText) || ok(0, "missing " + r.url())); p.on("console", m => m.type() === "error" && ok(0, name + " " + m.text()));
  p.on("request", r => ok(!/^https?:/.test(r.url()) || r.url().startsWith(url), name + " external request"));
  await p.goto(url); await p.waitForSelector("#review:not([hidden])");
  const checkMedia = width===1280 || process.argv[3];
  const mediaBrowser = checkMedia && await open();
  const mediaPage = checkMedia && await mediaBrowser.newPage();
  if (checkMedia) await mediaPage.goto(url);
  const decoding = checkMedia && media(mediaPage);
  await p.bringToFront();
  const tabs = await p.$$eval("#tabs a", l => l.map(a => a.getAttribute("href")));
  const shot = n => p.screenshot({ path: `${out}/${name}_${n}.png` }), rest = ms => new Promise(r => setTimeout(r, ms));
  for (const t of tabs) { await p.evaluate(h => { location.hash = h; }, t); await rest(240); ok(await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), `${name} ${t} scrolls sideways`); ok(await p.$eval("#view", v => v.querySelector("h1") && !/undefined|NaN/.test(v.innerText)), name + " " + t + " text"); if (t !== "#comments") ok(await p.$("#view .note"), name+" "+t+" comment");
    await shot(t.slice(1)); }
  await p.evaluate(() => { location.hash = "map"; }); await rest(300);
  for (const l of ["2", "1", "-1", "0"]) { await p.click(`[data-set=level] [data-v="${l}"]`); await rest(250); await shot("floor" + l); }
  for (const m of ["classic", "big", "resort"]) { await p.click(`[data-set=map] [data-v=${m}]`); await rest(350); await (await p.$("#box")).screenshot({ path: `${out}/${name}_map_${m}.png` }); }
  await p.click("[data-z='1.6']"); await p.click("[data-z='1.6']"); await rest(200); ok(await p.evaluate(() => +document.querySelector("#layer").style.transform.match(/scale\((.*)\)/)[1] > 2.4), name + " zoom"); await shot("zoomed");
  const r = await (await p.$("#box")).boundingBox(), t0 = await p.evaluate(() => document.querySelector("#layer").style.transform);
  await p.mouse.move(r.x + r.width / 2, r.y + r.height / 2); await p.mouse.down(); await p.mouse.move(r.x + r.width / 2 + 70, r.y + r.height / 2 + 40, { steps: 5 }); await p.mouse.up(); ok(t0 !== await p.evaluate(() => document.querySelector("#layer").style.transform), name + " drag"); ok(!(await p.$("dialog[open]")), name + " drag opened something");
  await p.click("#kinds [data-k=doors]"); ok(await p.$("[data-door]"), name + " doors on the map"); ok(await p.evaluate(() => +document.querySelector("#layer").style.transform.match(/scale\((.*)\)/)[1] > 2.4), name + " keeps the zoom " + await p.evaluate(() => document.querySelector("#layer").style.transform));
  await p.click(".strip [data-shot]"); await rest(400); await shot("photo"); await p.click("#body [data-shot]:last-child"); await rest(200); await p.click("#shut"); ok(!(await p.$("dialog[open]")), name + " closes");
  await p.evaluate(() => { location.hash = "weapons"; }); await rest(300); await p.click("[data-open='weapon:ak']"); await rest(200); await p.click("[data-w=tier] [data-v='5']"); await p.click("[data-w=up] [data-v='1']"); await rest(300); await shot("weapon"); await p.click("#shut");
  await p.type("#q", "fire"); await rest(200); ok(await p.$$eval("#hits button", l => l.length > 5), name + " search"); await shot("search"); await p.click("#hits button"); await rest(300); ok(await p.$("dialog[open]"), name + " search opens"); await p.click("#shut"); await p.$eval("#q",el=>el.value="");
  const visit = async id => {
    await p.evaluate(hash => { location.hash = hash; }, id);
    await p.waitForSelector(`#tabs [href="#${id}"][aria-current]`);
  };
  const click = selector => p.$eval(selector, el => el.click());
  const close = async () => {
    ok(await p.$eval("dialog", d => d.open && d.scrollWidth <= d.clientWidth + 1 && !/undefined|NaN/.test(d.innerText)), name + " detail sheet");
    await click("#shut");
  };
  await visit("magic");
  ok(await p.evaluate(() => document.querySelectorAll(".school .spell").length === GAME.spells.length &&
    document.querySelectorAll(".spell .buff").length === GAME.glows.filter(g => g.spell).length &&
    GAME.spells.every(s => GAME.clips[s.id] && Object.keys(GAME.glow.odds).every(t => GAME.glows.some(g => g.spell === s.id && g.rarity === t)))), name + " spell tiers");
  await click('[data-set=school] [data-v=ice]');
  await click(".spell summary");
  ok(await p.$eval(".spell details", el => el.open && el.innerText.includes("Ice Slide")), name + " Ice Patch upgrades");
  await p.$eval(".spell", el => el.scrollIntoView({block:"start"})); await rest(250); await shot("ice");
  await visit("glow-ups");
  for (const id of ["cards", "frost_shot"]) {
    await p.select("#forSpell", id);
    ok(await p.evaluate(id => document.querySelectorAll(".glow").length === GAME.glows.filter(g => g.spell === id || g.requires?.weapon === id).length, id), name + " filter " + id);
  }
  await visit("stations");
  for (const id of ["case","wave","steam","bar","boiler","big_slide","tutor","slots","lazy_river","diving_board","blue"]) {
    await click(`[data-open="feature:${id}"]`);
    if (id === "case" || id === "bar") { await rest(120); await shot(id); }
    await close();
  }
  await visit("enemies");
  for (const [id, count] of await p.evaluate(() => Object.entries(GAME.maps).map(([id,m]) => [id,Object.keys(m.bodies).length]))) {
    await click(`[data-set=cast] [data-v="${id}"]`);
    ok(await p.$$eval(".cast .m", l => l.length) === count, name + " models " + id);
    if (id !== "resort") await shot("cast_" + id);
  }
  await visit("perks");
  await click("[data-drinks]"); await shot("drinks");
  await click('[data-open="drink:nightcap"]'); await close();
  await visit("weapons");
  await click('[data-open="weapon:cards"]'); await click('[data-page="toys"]');
  await p.waitForSelector("[data-set=cardKind]");
  await p.$eval(".deck-intro video", async v => { await v.play(); v.pause(); });
  ok(await p.evaluate(() => document.querySelector(".deck-intro").textContent.includes(GAME.cards.reduce((n,c) => n+c.count,0) + " cards") &&
    GAME.cards.every(c => document.querySelector("#view").innerText.includes(c.page || c.name))), name + " card counts and names");
  await click('[data-set=cardKind] [data-v=big]');
  ok(await p.$$eval(".ups .row", l => l.length) === await p.evaluate(() => GAME.cards.filter(c => c.kind === "big").length), name + " big creatures");
  await p.$eval("[data-set=cardKind]", el => el.scrollIntoView()); await shot("cards");
  await visit("darker"); await click("[data-swap] button:last-child");
  ok(await p.$eval(".duo img", i => i.src.includes("resort_")), name + " light switch");

  await visit("effects");
  ok(!await p.$("#view video"),"poster first");
  const flagged=await p.evaluate(()=>GAME.effects.find(x=>x.flash?.ok===false)?.id);
  if (flagged) {
    await p.type("#filter",flagged);
    await click("[data-film]"); await rest(100);
    ok(await p.$eval(".film",el=>!!el.querySelector(".flash")&&el.querySelector("video").paused),"flash warning stops autoplay");
    await click("#shut"); await p.$eval("#filter",el=>{el.value=""; el.dispatchEvent(new Event("input"));});
  }
  await click("[data-film]"); await p.waitForSelector(".film video"); await click("[data-filmset=speed]"); await click("[data-filmset=loop]");
  ok(await p.$eval(".film video",v=>!v.loop&&v.playbackRate===.5),"speed and loop");
  if (await p.$("[data-filmset=dark]")) { await click("[data-filmset=dark]"); ok(await p.$eval(".film video",v=>v.src.includes("dark")),"dark film"); }
  const first = await p.$eval(".film",el=>el.dataset.ref);
  await p.keyboard.press("ArrowRight"); ok(await p.$eval(".film",el=>el.dataset.ref)!==first,"next film");
  await click("[data-move='-1']"); await p.waitForFunction(()=>document.querySelector(".film video").currentTime>0); await shot("film");
  await click("[data-listen]"); await p.waitForSelector(".sound.target");
  await click(".target .play"); await p.waitForSelector(".sound.active"); await click("#stop");
  await click("#raw"); await click("#mix");
  await p.select("#groups","Weapons"); await click("[data-variant]"); await click("#stop");
  await click("[data-playgroup]");
  const firstSound = await p.$eval("#now span", el=>el.textContent);
  await p.waitForFunction(name=>document.querySelector("#now span").textContent && document.querySelector("#now span").textContent!==name, {timeout:5000},firstSound);
  await click("#skip"); await click("#stop");
  await p.select("#groups","Music"); await click(".play"); await p.waitForSelector(".sound.active"); await click("#stop");
  await visit("copy");
  await click("#changed");
  ok(await p.evaluate(()=>GAME.copy.filter(x=>x.change).every(x=>x.change.after===x.text)),"review matches game data");
  await shot("changed"); await click("#changed");
  await p.select("#groups","Map signs");
  ok(await p.evaluate(()=>GAME.copy.some(x=>x.id.startsWith("signs."))),"room signs included");
  await p.select("#groups","");
  await p.type("#filter","pause_title"); await click("[data-read]"); await p.reload();
  await p.waitForSelector("#review:not([hidden])"); await p.type("#filter","pause_title");
  ok(await p.$eval("[data-read]",el=>el.checked),name+" remembers read");
  await decoding;
  if (checkMedia) { await mediaBrowser.close(); await feedback(p,visit,click,shot); }
  await p.goto(url+"#sound:ak"); await p.waitForSelector('[data-ref="sound:ak"].target');
  await p.goto(url+"#copy:strings.pause_title"); await p.waitForSelector('[data-ref="copy:strings.pause_title"].target');
  await p.goto(disk+"#sounds");
  ok(!await p.$(".note, #review:not([hidden]),nav [href='#comments']"),name+" static");
  console.log(width+"px: "+tabs.length+" sections checked"); await b.close(); };
try {
await Promise.all([["phone", 390, 844, true], ["small", 360, 640, true], ["desk", 1280, 860, false]].filter(x => !process.argv[3] || x[0] === process.argv[3]).map(run));
} finally { fixture.stdin.end("exit\n"); }
console.log(bad ? bad + " faults" : "all fine"); process.exit(bad ? 1 : 0);

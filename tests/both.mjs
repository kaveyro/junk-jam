// One person with keyboard, mouse and a gamepad: question in the lobby, switching, a race with the gamepad, a shooter with the mouse, a guest who does the same.   node tests/both.mjs [url]   -> shots/both_*.jpg
import { Page, end } from './web.mjs'; import { early } from './fakepad.mjs';
const base = process.argv[2] || 'http://127.0.0.1:8787', wait = ms => new Promise(r => setTimeout(r, ms)), room = Array.from({ length: 4 }, () => 'ABCDEFGHJKLMNPQRSTUVWXYZ'[Math.random() * 24 | 0]).join('');
let bad = 0; const is = async (p, what, js, want) => { const v = await p.js(js), ok = v === want; if (!ok) bad++; console.log(ok ? 'ok  ' : 'FAIL', what, ok ? '' : `${v} instead of ${want}`); };
const tap = async (p, b, i = 0) => { await p.js(`btn(${i},${b},true)`); await wait(150); await p.js(`btn(${i},${b},false)`); await wait(350); };
const h = await Page.open(`${base}/?args=room=${room}`, 960, 540, false, early); await h.until('window.READY', 40); await h.js('document.getElementById("go").click()'); await wait(1500);
await h.key('KeyD', 200); await h.js('plug(0)'); await wait(400); await tap(h, 0); await h.shot('both_who'); await is(h, 'question, nobody joined yet', 'HANDS', 'kbm1'); await tap(h, 0); await is(h, '"It is me": one seat, gamepad in the hand', 'HANDS', 'pad1');
await tap(h, 9); await wait(300); await h.shot('both_menu'); await is(h, 'Start opens the menu', 'PHASE', 'lobby'); await tap(h, 1); await wait(200);
await h.key('KeyA', 250); await is(h, 'keyboard touched', 'HANDS', 'kbm1'); await h.js('ax(0,1,0)'); await wait(400); await is(h, 'stick touched', 'HANDS', 'pad1'); await h.js('ax(0,0,0)'); await wait(300); await h.shot('both_lobby');
const g = await Page.open(`${base}/#${room}`, 960, 540, false, early); await g.until('window.READY', 40); await g.js('document.getElementById("go").click()'); await wait(2500); await g.js('plug(0)'); await wait(400); await tap(g, 0); await tap(g, 0); await is(g, 'guest with both', 'HANDS', 'pad1');
await h.js("window.PLAY='karts'"); await h.until("PHASE==='intro'", 10); await wait(900); await h.shot('both_race_intro'); await tap(h, 0); await tap(g, 0); await h.until("PHASE==='play'", 6); await is(h, 'race started with the gamepad', 'PHASE', 'play'); await wait(3600);
await h.js('btn(0,0,true);ax(0,0.3,0)'); await wait(1500); await h.shot('both_race'); await h.js('btn(0,0,false);ax(0,0,0)');
await h.js("window.PLAY='circuit'"); await h.until("PHASE==='intro'", 10); await wait(900); await tap(h, 0); await tap(g, 0); await wait(900); await h.shot('both_shooter_intro'); await is(h, 'the shooter waits for the keyboard', 'PHASE', 'intro'); await is(h, 'keyboard counts', 'HANDS', 'kbm1');
await h.key('Space', 80); await g.key('Space', 80); await h.until("PHASE==='play'", 6); await is(h, 'shooter started', 'PHASE', 'play'); await wait(2500); await h.key('KeyW', 700); await h.shot('both_shooter'); await g.shot('both_shooter_g');
for (const q of [h, g]) if (q.errs().length) { bad++; console.log(q.errs().slice(0, 5).join('\n')); }
console.log(bad ? 'BOTH FAIL' : 'BOTH OK'); await end();

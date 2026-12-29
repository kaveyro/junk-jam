// The gamepad of a person with both is unplugged in the middle of a game and comes back.   node tests/unplug.mjs [url]
import { Page, end } from './web.mjs'; import { early } from './fakepad.mjs';
const base = process.argv[2] || 'http://127.0.0.1:8787', wait = ms => new Promise(r => setTimeout(r, ms)); let bad = 0;
const is = async (what, want) => { const v = await h.js('HANDS'); if (v !== want) bad++; console.log(v === want ? 'ok  ' : 'FAIL', what, v); };
const tap = async (b, i = 0) => { await h.js(`btn(${i},${b},true)`); await wait(150); await h.js(`btn(${i},${b},false)`); await wait(350); };
const h = await Page.open(base, 960, 540, false, early); await h.until('window.READY', 40); await h.js('document.getElementById("go").click()'); await wait(1500);
await h.js("window.PLAY='bumper+'"); await h.until("PHASE==='intro'", 10); await wait(800); await h.key('Space', 80); await h.until("PHASE==='play'", 8); await wait(1500);
await h.js('plug(0)'); await wait(300); await tap(0); await is('picked up in the middle of a game, no question', 'pad1');
await h.js("(() => { const p = PADS[0]; PADS[0] = null; p.connected = false; const e = new Event('gamepaddisconnected'); e.gamepad = p; dispatchEvent(e); })()"); await wait(600); await is('unplugged: the keyboard goes on, no bot', 'kbm1');
await h.js('plug(0)'); await wait(300); await h.js('ax(0,1,0)'); await wait(400); await is('plugged in again', 'pad1'); await h.js('ax(0,0,0)');
if (h.errs().length) { bad++; console.log(h.errs().slice(0, 5).join('\n')); }
console.log(bad ? 'UNPLUG FAIL' : 'UNPLUG OK'); await end();

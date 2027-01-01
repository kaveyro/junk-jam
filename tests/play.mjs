// One real player with bots, keys held and tapped as told: a picture every few seconds and the frame rate.   node tests/play.mjs <game> [seconds] [hold=KeyW] [tap=Space:900,KeyK:2000] [every=5] [url=...]   -> shots/play_<game>_*.jpg
import { Page, end, cmd } from './web.mjs';
const [m, sec = 30] = process.argv.slice(2), o = Object.fromEntries(process.argv.slice(3).filter(x => x.includes('=')).map(x => [x.slice(0, x.indexOf('=')), x.slice(x.indexOf('=') + 1)])), w = t => new Promise(r => setTimeout(r, t));
const h = await Page.open(`${o.url || 'http://127.0.0.1:8787'}/${o.args ? '?args=' + o.args : ''}`, 1280, 720); await h.until('window.READY', 40); await h.js('document.getElementById("go").click()'); await w(1200);
for (let i = 0; i < 3; i++) { await h.click(1120, 634); await w(250); }
await h.js(`window.PLAY='${m}'`); await h.until("window.PHASE=='intro'", 8); await w(1500); await h.js("window.PLAY='go'"); await h.until("window.PHASE=='play'", 8);
for (const k of (o.hold || '').split(',').filter(Boolean)) await cmd('Input.dispatchKeyEvent', { type: 'keyDown', key: k.slice(-1).toLowerCase(), code: k, windowsVirtualKeyCode: k.charCodeAt(k.length - 1) }, h.s);
const taps = (o.tap || '').split(',').filter(Boolean).map(x => x.split(':')).map(([k, ms]) => [k, +ms, Date.now() + +ms]), t0 = Date.now(), fps = []; let n = 0, next = t0;
while (Date.now() - t0 < sec * 1000 && await h.js('window.PHASE') === 'play') {
  for (const t of taps) if (Date.now() > t[2]) { await h.key(t[0], +(o.press || 60)); t[2] = Date.now() + t[1]; }
  if (Date.now() > next) { next += (o.every || 5) * 1000; await h.shot(`play_${m}_${String(Math.round((Date.now() - t0) / 1000)).padStart(3, '0')}`); if (n++ % 3 === 1) fps.push(await h.fps()); } await w(30); }
console.log(m, Math.round((Date.now() - t0) / 1000) + ' s', await h.js('window.PHASE'), 'fps', fps.join(' '), [...new Set(h.errs())].slice(0, 6).join('\n')); await end();

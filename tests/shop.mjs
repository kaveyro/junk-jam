// Short Circuit in an invisible browser: the shop, a walk, and how many sounds start per second (a hum = hundreds).   node tests/shop.mjs [url]   -> shots/shop_*.jpg
import { Page, end, cmd } from './web.mjs';
const base = process.argv[2] || 'http://127.0.0.1:8787', wait = ms => new Promise(r => setTimeout(r, ms));
const h = await Page.open(base, 1280, 720); await h.until('window.READY', 40);
await h.js(`window.N=0; for (const c of [AudioBufferSourceNode, AudioScheduledSourceNode]) if (Object.hasOwn(c.prototype,'start')) { const s=c.prototype.start; c.prototype.start=function(...a){ if (c===AudioBufferSourceNode||!(this instanceof AudioBufferSourceNode)) window.N++; return s.apply(this,a); }; } 1`);
await h.js('document.getElementById("go").click()'); await wait(700); await h.js("window.PLAY='circuit+'"); await wait(2500); await h.js("window.PLAY='go'"); await wait(1500);
const m = (type, x, y, o = {}) => cmd('Input.dispatchMouseEvent', { type, x, y, ...o }, h.s);
const rate = async (n, s = 4) => { await h.js('window.N=0;1'); await wait(s * 1000); console.log(n.padEnd(22), ((await h.js('window.N')) / s).toFixed(1), 'sounds a second'); };
await h.shot('shop_0'); await h.key('Digit8', 80); await wait(300); await h.key('Digit6', 80); await wait(400); await h.shot('shop_1'); await h.key('KeyX', 80); await wait(300); await h.key('Digit1', 80); await wait(400); await h.shot('shop_2');
await h.key('Space', 80); await m('mouseMoved', 640, 360); await m('mousePressed', 640, 560, { button: 'left', buttons: 1, clickCount: 1 }); await wait(60); await m('mouseReleased', 640, 560, { button: 'left', clickCount: 1 }); await wait(1500); console.log('locked:', await h.js('!!document.pointerLockElement'));
await rate('standing'); await h.shot('shop_3'); const w = h.key('KeyW', 3000); await rate('walking', 3); await w; await h.shot('shop_4');
if (h.errs().length) console.log(h.errs().slice(0, 4).join('\n')); await end();

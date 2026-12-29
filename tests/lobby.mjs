// Host and guest in the lobby: the guest walks, both screens have to show the same.   node tests/lobby.mjs [url]   -> shots/lobby_h.jpg, lobby_g.jpg
import { Page, end } from './web.mjs';
const base = process.argv[2] || 'http://127.0.0.1:8787', wait = ms => new Promise(r => setTimeout(r, ms)), room = Array.from({ length: 4 }, () => 'ABCDEFGHJKLMNPQRSTUVWXYZ'[Math.random() * 24 | 0]).join('');
const h = await Page.open(`${base}/?args=room=${room}`, 960, 540); await h.until('window.READY', 40); await h.js('document.getElementById("go").click()'); const g = await Page.open(`${base}/#${room}`, 960, 540); await g.until('window.READY', 40); await g.js('document.getElementById("go").click()'); await wait(1500);
await g.key('KeyS', 700); await g.key('KeyA', 900); await h.key('KeyD', 900); await wait(500); await h.shot('lobby_h'); await g.shot('lobby_g'); for (const q of [h, g]) if (q.errs().length) console.log(q.errs().slice(0, 4).join('\n')); await end();

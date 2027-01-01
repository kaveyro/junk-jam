// Writing and drawing games with one real player and bots, every question gets an answer: pictures of every step.   node tests/draw.mjs <game> [seconds] [url]   -> shots/draw_<game>_*.jpg
import { Page, end } from './web.mjs';
const m = process.argv[2], sec = +(process.argv[3] || 50), b = process.argv[4] || 'http://127.0.0.1:8787', w = t => new Promise(r => setTimeout(r, t));
const h = await Page.open(`${b}/`, 1280, 720); await h.until('window.READY', 40); await h.js('document.getElementById("go").click()'); await w(1200);
for (let i = 0; i < 3; i++) { await h.click(1120, 634); await w(250); }
await h.js(`window.PLAY='${m}'`); await h.until("window.PHASE=='intro'", 8); await h.key('Space'); let last = '', n = 0;
for (let t = Date.now(); Date.now() - t < sec * 1000;) { const a = await h.js('window.ASK || ""');
  if (a && a !== last) { last = a; await w(900); await h.shot(`draw_${m}_${String(n++).padStart(2, '0')}_${a.split(' ')[0]}`);
    if (a.startsWith('draw')) { await h.drag([[450, 300], [600, 200], [800, 420], [450, 300]]); await w(200); if (!process.env.LATE && m !== 'doodle') await h.click(907, 667); else await w(900);  }
    else if (a.startsWith('text')) { for (const k of ['KeyD', 'KeyA', 'KeyD']) await h.key(k, 40); await h.key('Enter'); await w(300); if (a === await h.js('window.ASK')) { await h.key('KeyW', 40); await h.shot(`draw_${m}_${String(n++).padStart(2, '0')}_again`); } }
    else await h.key('KeyA', 120); }
  else { await w(2000); await h.shot(`draw_${m}_${String(n++).padStart(2, '0')}_show`); } }
console.log(m, await h.js('window.PHASE'), [...new Set(h.errs())].slice(0, 6).join('\n')); await end();

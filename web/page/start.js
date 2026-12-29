// Loads the packed game (gzip, because Cloudflare does not compress .pck) and starts it.
(() => {
  const $ = i => document.getElementById(i), de = (() => { try { return localStorage.jjlang === 'de'; } catch { return false; } })(), t = (a, b) => de ? b : a, say = s => { $('say').textContent = s; }, bar = w => { $('bar').firstElementChild.style.width = w * 100 + '%'; };
  const tips = [['Waking up the toaster …', 'Der Toaster wird geweckt …'], ['Sorting single socks …', 'Einzelne Socken werden sortiert …'], ['Blowing dust off the cartridges …', 'Staub wird von den Kassetten gepustet …'], ['Counting googly eyes …', 'Wackelaugen werden gezählt …'], ['Convincing the cactus …', 'Der Kaktus wird überredet …']]; let k = Math.random() * tips.length | 0;
  const tip = () => say(t(...tips[k++ % tips.length])); tip(); const clock = setInterval(tip, 2600), stop = s => { clearInterval(clock); say(s); };
  // silent in the background
  const ctx = []; if (window.AudioContext) { const A = window.AudioContext; window.AudioContext = class extends A { constructor(...a) { super(...a); ctx.push(this); } }; }
  document.addEventListener('visibilitychange', () => ctx.forEach(c => { if (document.hidden) { if (c.state === 'running') { c.was = true; c.suspend(); } } else if (c.was) { c.was = false; c.resume(); } }));
  addEventListener('webglcontextlost', e => { if (e.target !== $('canvas')) return; e.preventDefault(); e.stopImmediatePropagation(); $('start').classList.remove('off'); $('ps5').hidden = true; stop(t('The graphics card has lost the game.', 'Die Grafikkarte hat das Spiel verloren.')); $('go').hidden = false; $('go').textContent = t('Reload', 'Neu laden'); $('go').onclick = () => location.reload(); }, true);
  addEventListener('contextmenu', e => e.preventDefault()); addEventListener('hashchange', () => location.reload());
  addEventListener('keydown', e => { if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Tab'].includes(e.code) && document.activeElement === $('canvas')) e.preventDefault(); });
  const S = window.PACKED, sum = Object.values(S).flat().reduce((a, b) => a + b, 0); let have = 0;
  const part = async n => { for (let v = 0, got = 0; ; v++) try {
    const r = await fetch(n + '?' + window.BUILD, { cache: v ? 'no-store' : 'default' }); if (!r.ok) throw new Error(n + ' ' + r.status); const out = [], rd = r.body.getReader(); let mine = 0;
    for (;;) { const { done, value } = await rd.read(); if (done) break; out.push(value); mine += value.length; if (mine > got) { have += mine - got; got = mine; bar(Math.min(1, have / sum) * .85); } }
    return new Blob(out); } catch (e) { if (v > 3) throw e; await new Promise(r => setTimeout(r, 700 * (v + 1))); } };
  const load = async (n, c) => new Response(new Blob(await Promise.all(Array.from({ length: c }, (_, i) => part(n + i + '.bin')))).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  const T0 = performance.now(), mark = n => { (window.TIMES ||= {})[n] = Math.round(performance.now() - T0); };
  // Windows compiles shaders slowly and Godot waits for each one. All at once here, Godot then finds them in the browser's cache. The lobby first, the games while people gather.
  const shader = async () => {
    if (location.search.includes('noshader')) return;
    try {
      const { e, z, p } = await (await fetch('shader.json?' + window.BUILD)).json(), g = document.createElement('canvas').getContext('webgl2', { alpha: false, antialias: false }); for (const x of g.getSupportedExtensions()) if (e.includes(x)) g.getExtension(x);      // exactly Godot's choice, it is part of the cache key
      const K = g.getExtension('KHR_parallel_shader_compile'); if (!K) return;
      const make = ({ q, a, t }) => { const o = g.createProgram(); q.forEach((s, i) => { const h = g.createShader(i ? g.FRAGMENT_SHADER : g.VERTEX_SHADER); g.shaderSource(h, s.map(n => z[n]).join('\n')); g.compileShader(h); g.attachShader(o, h); }); for (const [i, n] of a) g.bindAttribLocation(o, i, n); if (t) g.transformFeedbackVaryings(o, t[0], t[1]); g.linkProgram(o); return o; };
      const run = async (l, max, f) => { const t0 = performance.now(), o = l.map(make); let n = 0; while (n < o.length && performance.now() - t0 < max) { await new Promise(r => setTimeout(r, 60)); n = o.filter(x => g.getProgramParameter(x, K.COMPLETION_STATUS_KHR)).length; f?.(n / o.length); } return o; };
      const keep = window.KEEP = [g, await run(p.filter(x => !x.s), 45000, w => bar(Math.max(.85 * Math.min(1, have / sum), have >= sum ? .85 + .08 * w : 0)))]; mark('shader');
      (async () => { const l = p.filter(x => x.s), n = navigator.hardwareConcurrency > 8 ? 24 : 4; for (let i = 0; i < l.length; i += n) keep.push(await run(l.slice(i, i + n), 30000)); mark('shader_all'); })();      // held on to, otherwise the browser throws them away
    } catch (e) { console.warn('shaders skipped', e); }
  };
  (async () => {
    const pre = shader(); const gl = document.createElement('canvas').getContext('webgl2'); if (!gl || typeof DecompressionStream === 'undefined') throw new Error(t('this browser is too old (WebGL 2 is missing)', 'dieser Browser ist zu alt (WebGL 2 fehlt)')); gl.getExtension('WEBGL_lose_context')?.loseContext();
    const [wasm, pck] = await Promise.all([load('wasm', S.wasm.length), load('pck', S.pck.length)]); mark('loaded'); await pre;
    const real = window.fetch; window.fetch = (u, o) => String(u && u.url || u).split('?')[0].endsWith('index.wasm') ? Promise.resolve(new Response(wasm, { headers: { 'Content-Type': 'application/wasm' } })) : real(u, o);
    const args = ['--main-pack', 'index.pck', '--', de ? 'lang=de' : 'lang=en']; for (const a of (new URLSearchParams(location.search).get('args') || '').split(',')) if (/^[a-z]+(=[\w.:/-]*)?$/.test(a)) args.push(a);
    const e = new Engine(Object.assign({}, GODOT_CONFIG, { args, mainPack: 'index.pck', canvas: $('canvas'), focusCanvas: false }));
    await e.init('index'); mark('init'); e.copyToFS('index.pck', pck); bar(.93); await new Promise(r => setTimeout(r, 40)); await e.start({ args }); mark('started'); bar(1); $('bar').hidden = true; clearInterval(clock); say(t('Best on a big screen. Gamepads, keyboards and phones can all play.', 'Am besten auf einem großen Bildschirm. Controller, Tastaturen und Handys können mitspielen.'));
    const go = $('go'); go.textContent = t('Open the attic', 'Dachboden öffnen'); go.hidden = false; go.focus(); const ps = $('ps5'); ps.textContent = t('PS5 controller not reacting?', 'PS5-Controller reagiert nicht?'); ps.hidden = false; ps.onclick = () => window.PS5?.(); const f = () => { $('start').classList.add('off'); $('start').inert = true; $('canvas').focus(); }; go.onclick = f; if (args.includes('test') || args.includes('auto')) f(); window.READY = true;
  })().catch(e => { console.error(e); $('bar').hidden = true; stop(t('That did not work: ', 'Das hat nicht geklappt: ') + (e && e.message || e)); });
})();

// Junk Jam: meeting point for the players of one room. Knows nothing about the game, passes messages between the host and everybody else, stores no names.
//   /r/CODE?k=token&h=1   the host opens the room, with the same token it may come back within 25 s
//   /r/CODE?k=token       a guest (own computer)          /r/CODE?k=token&p=1   a phone as controller
// Host -> room: [target, ...bytes]   target 0 = all computers, 1..250 = this one.   Room -> host: [sender, kind, ...bytes]   kind 0 computer came, 1 phone came, 2 left, 3 message.
// Others only send bytes (or text) to the host and get what the host sends them.
import { DurableObject } from 'cloudflare:workers';
const GRACE = 25000, MAX_PEERS = 24, BIG_HOST = 1 << 20, BIG_GUEST = 1 << 18, RATE = 90;      // messages per second and connection
const CLOSE = { taken: 4009, none: 4004, full: 4013, gone: 4010, again: 4001, rude: 4029 };
const enc = new TextEncoder();

export default {
  async fetch(req, env) {
    const u = new URL(req.url), m = /^\/r\/([A-Z]{4})$/.exec(u.pathname);
    if (!m) return u.pathname.startsWith('/r/') ? new Response('No such room', { status: 404 }) : env.ASSETS.fetch(req);
    if (req.headers.get('Upgrade') !== 'websocket') return new Response('Expected WebSocket', { status: 426 });
    if (!/^[a-z0-9]{8,40}$/.test(u.searchParams.get('k') || '')) return new Response('Bad key', { status: 400 });
    return env.ROOM.getByName(m[1]).fetch(req);
  },
};

export class Room extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env); this.rate = new Map(); this.byId = new Map(); this.host = null;
    for (const ws of ctx.getWebSockets()) { const a = ws.deserializeAttachment(); if (!a || a.old) continue; if (a.id === 0) this.host = ws; else this.byId.set(a.id, ws); }      // after a nap
    ctx.blockConcurrencyWhile(async () => { this.room = (await ctx.storage.get('room')) || null; });      // {key: token of the host, ids: {token: id}, away: time}
  }
  async fetch(req) {
    const u = new URL(req.url), key = u.searchParams.get('k'), [client, ws] = Object.values(new WebSocketPair());
    const no = why => { ws.accept(); ws.close(CLOSE[why], why); return new Response(null, { status: 101, webSocket: client }); };
    if (u.searchParams.get('h') === '1') {
      if (this.room && this.room.key !== key && (this.host || Date.now() - this.room.away < GRACE)) return no('taken');
      const back = this.room && this.room.key === key;
      if (!back) { for (const o of this.ctx.getWebSockets()) this.bye(o, 'gone'); this.byId.clear(); this.room = { key, ids: {}, away: 0 }; }
      else if (this.host) this.bye(this.host, 'again');
      this.room.away = 0; await this.ctx.storage.put('room', this.room); await this.ctx.storage.deleteAlarm();
      this.ctx.acceptWebSocket(ws); ws.serializeAttachment({ id: 0 }); this.host = ws;
      for (const [id, o] of this.byId) this.toHost(id, o.deserializeAttachment().phone ? 1 : 0);      // tell a returning host who is still here
    } else {
      if (!this.room) return no('none');
      const phone = u.searchParams.get('p') === '1'; let id = this.room.ids[key];
      if (!id) {
        if (this.byId.size >= MAX_PEERS) return no('full');
        const used = new Set([...Object.values(this.room.ids)]); for (id = 2; used.has(id) && id < 251; id++);
        if (id > 250) return no('full');
        this.room.ids[key] = id; await this.ctx.storage.put('room', this.room);
      }
      const old = this.byId.get(id); if (old) this.bye(old, 'again');
      this.ctx.acceptWebSocket(ws); ws.serializeAttachment({ id, phone }); this.byId.set(id, ws); this.toHost(id, phone ? 1 : 0);
    }
    return new Response(null, { status: 101, webSocket: client });
  }
  bye(ws, why) { try { ws.serializeAttachment({ old: true }); ws.close(CLOSE[why], why); } catch {} this.rate.delete(ws); }
  toHost(id, kind, data) {
    if (!this.host) return; const n = data ? data.byteLength : 0, b = new Uint8Array(2 + n); b[0] = id; b[1] = kind; if (n) b.set(new Uint8Array(data), 2);
    try { this.host.send(b); } catch {}
  }
  webSocketMessage(ws, msg) {
    const a = ws.deserializeAttachment(); if (!a || a.old) return;
    const now = Date.now(), r = this.rate.get(ws) || { t: now, n: 0 }; if (now - r.t > 2000) { r.t = now; r.n = 0; } r.n++; this.rate.set(ws, r);
    if (typeof msg === 'string') msg = enc.encode(msg).buffer;
    if (r.n > RATE * 2 * (a.id ? 1 : 3) || msg.byteLength > (a.id ? BIG_GUEST : BIG_HOST)) { this.bye(ws, 'rude'); this.left(a); return; }
    if (a.id) { this.toHost(a.id, 3, msg); return; }
    if (msg.byteLength < 2) return;
    const to = new Uint8Array(msg)[0], body = msg.slice(1);
    if (to) { try { this.byId.get(to)?.send(body); } catch {} return; }
    for (const o of this.byId.values()) if (!o.deserializeAttachment().phone) try { o.send(body); } catch {}
  }
  async left(a) {
    if (a.id) { this.byId.delete(a.id); this.toHost(a.id, 2); return; }
    this.host = null; if (!this.room) return;
    this.room.away = Date.now(); await this.ctx.storage.put('room', this.room); await this.ctx.storage.setAlarm(Date.now() + GRACE);
  }
  async webSocketClose(ws, code) { const a = ws.deserializeAttachment(); this.rate.delete(ws); try { ws.close(code >= 1000 && code < 5000 && ![1004, 1005, 1006, 1015].includes(code) ? code : 1000); } catch {} if (a && !a.old) { ws.serializeAttachment({ old: true }); await this.left(a); } }
  async webSocketError(ws) { await this.webSocketClose(ws, 1000); }
  async alarm() {
    if (this.host) return;
    for (const ws of this.ctx.getWebSockets()) this.bye(ws, 'gone');
    this.byId.clear(); this.room = null; await this.ctx.storage.deleteAll();
  }
}

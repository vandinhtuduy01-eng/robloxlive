// relay/index.js — TikTok LIVE -> Roblox Catwalk relay (thêm vào dự án có sẵn, giữ kiến trúc poll)
// Chạy:  node relay/index.js      Env: PORT(8788), RELAY_KEY(demo-key), ROBLOX_COOKIE, TIKTOK_USER(tùy chọn)
// tiktok-live-connector@2.6.0 : API mới TikTokLiveConnection (không dùng legacy WebcastPushConnection)
const http = require("node:http");
const path = require("node:path");
const os = require("node:os");
const fs = require("node:fs");

const PORT = Number(process.env.PORT || 8788);
const KEY = process.env.RELAY_KEY || "demo-key";
const RBX_COOKIE = process.env.ROBLOX_COOKIE || "";
const UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/125 Safari/537.36";

/* ============================ CONFIG ============================ */
const CFG = {
  turnSeconds: 12,        // avatar trên sàn
  judgeSeconds: 6,        // phán xét (bar + cổng mở)
  exitSeconds: 4,         // rời sàn
  queueMax: 50,
  cooldownSeconds: 60,
  cacheTtlSeconds: 600,
  rateLimitPerMinute: 30,
  heavenThreshold: 500,   // R$ — game đọc qua /api/state
  gifts: [                // quà nhỏ/just vừa/lớn — chỉnh thoải mái
    { tier: "small",  match: ["rose", "flower", "tulip"],                 coins: 1 },
    { tier: "medium", match: ["gg", "ice cream", "perfume", "box of hearts"], coins: 99 },
    { tier: "large",  match: ["lion", "galaxy", "rose forever", "sports car"], coins: 29999 },
  ],
};

/* ========================= ROBLOX PROXY =========================
   Đã kiểm tra thật 21/12/2026 từ IP datacenter:
   - users/avatar/thumbnails(avatar): OK guest
   - economy detail: 404 guest ; catalog items/details: 403 XSRF guest ; avatar-3d: 403 guest
     => cần ROBLOX_COOKIE. Không cookie => status API_BLOCKED, KHÔNG tính 0, không bịa giá. */
const cache = new Map();
function cached(k, fn) {
  const c = cache.get(k);
  if (c && Date.now() - c.at < CFG.cacheTtlSeconds * 1000) return Promise.resolve(c.val);
  return fn().then((v) => { cache.set(k, { at: Date.now(), val: v }); return v; });
}
async function rq(url, init = {}, tries = 3) {
  for (let i = 0; i < tries; i++) {
    let res;
    try {
      res = await fetch(url, { ...init, headers: { "User-Agent": UA, ...(RBX_COOKIE ? { Cookie: RBX_COOKIE } : {}), ...(init.headers || {}) } });
    } catch (e) { if (i === tries - 1) throw e; continue; }
    if (res.status === 429) { await new Promise(r => setTimeout(r, 1500 * (i + 1))); continue; }
    return res;
  }
  throw new Error("rate-limited");
}
let csrf = "", csrfAt = 0;
async function getCsrf() {
  if (csrf && Date.now() - csrfAt < 20 * 60000) return csrf;
  try {
    const r = await fetch("https://auth.roblox.com/v2/login", {
      method: "POST",
      headers: { "Content-Type": "application/json", "User-Agent": UA, ...(RBX_COOKIE ? { Cookie: RBX_COOKIE } : {}) },
      body: "{}",
    });
    csrf = r.headers.get("x-csrf-token") || "";
    csrfAt = Date.now();
  } catch { csrf = ""; }
  return csrf;
}
const NAME_RE = /^[A-Za-z0-9](?:[A-Za-z0-9_]{1,18}[A-Za-z0-9])?$/;
const validName = (n) => NAME_RE.test(n) && (n.match(/_/g) || []).length <= 1;

async function resolveUser(name) {
  return cached("u:" + name.toLowerCase(), async () => {
    const r = await rq("https://users.roblox.com/v1/usernames/users", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ usernames: [name], excludeBannedUsers: true }),
    }).catch(() => null);
    if (!r || !r.ok) return null;
    const j = await r.json().catch(() => null);
    return (j && j.data && j.data[0]) || null;
  });
}
async function getAvatar(userId) {
  return cached("a:" + userId, async () => {
    const r = await rq(`https://avatar.roblox.com/v1/users/${userId}/avatar`).catch(() => null);
    return r && r.ok ? r.json() : null;
  });
}
async function getPrice(assetId) {
  return cached("p:" + assetId, async () => {
    try {
      const r1 = await rq(`https://economy.roblox.com/v2/assets/${assetId}/detail`);
      if (r1.ok) {
        const j = await r1.json();
        if (j.IsForSale === false) return { price: null, status: "OFFSALE" };
        if (typeof j.PriceInRobux === "number") return { price: j.PriceInRobux, status: "OK" };
        if (j.IsLimited || j.IsLimitedU) return { price: null, status: "LIMITED" };
        return { price: null, status: "NO_PRICE" };
      }
      const t = await getCsrf();
      const r2 = await rq("https://catalog.roblox.com/v1/catalog/items/details", {
        method: "POST",
        headers: { "Content-Type": "application/json", ...(t ? { "X-CSRF-TOKEN": t } : {}) },
        body: JSON.stringify({ items: [{ itemType: "Asset", id: assetId }] }),
      });
      if (r2.ok) {
        const it = ((await r2.json()).data || [])[0];
        const p = it && it.price && it.price.currentPrice && it.price.currentPrice.amount;
        if (typeof p === "number") return { price: p, status: "OK" };
        if (it && it.isForSaleable === false) return { price: null, status: "OFFSALE" };
        if (it && it.collectibleItemDetails) return { price: null, status: "LIMITED" };
        return { price: null, status: "NO_PRICE" };
      }
      return { price: null, status: RBX_COOKIE ? "API_ERROR" : "API_BLOCKED" };
    } catch { return { price: null, status: "API_ERROR" }; }
  });
}
async function getAvatarImage(userId) {
  return cached("img:" + userId, async () => {
    for (const ep of ["avatar-headless", "avatar"]) {
      const r = await rq(`https://thumbnails.roblox.com/v1/users/${ep}?userIds=${userId}&size=420x420&format=Png`).catch(() => null);
      if (!r || !r.ok) continue;
      const d = ((await r.json()).data || [])[0];
      if (d && d.state === "Completed") return d.imageUrl;
    }
    return "";
  });
}
async function buildOutfit(user) {
  const av = await getAvatar(user.id);
  if (!av) return null;
  const assets = [];
  let total = 0, pricedCount = 0;
  for (const a of (av.assets || [])) {
    const g = await getPrice(a.id);
    assets.push({ id: a.id, name: a.name || ("Asset " + a.id), type: (a.assetType && a.assetType.name) || "?", price: g.price, status: g.status });
    if (g.price != null) { total += g.price; pricedCount++; }
  }
  return {
    userId: user.id, name: user.name, assets, total, pricedCount,
    hasUnknownPrice: pricedCount < assets.length,
    image: await getAvatarImage(user.id),
    colors: (av.bodyColors || []).map((c) => [c.color.b, c.color.g, c.color.r].reverse()),
  };
}

/* ============================ QUEUE ============================= */
const events = [];            // event log cho game poll
let evSeq = 0;
function emit(type, data) { events.push({ seq: ++evSeq, t: Date.now(), type, data }); if (events.length > 300) events.splice(0, events.length - 300); }

const state = {
  current: null,              // {outfit..., tiktokUser, aura:[], startedAt, phase}
  pending: [],                // [{tiktokUser, name, aura:[], jump}]
  paused: false,
  top: [],                    // [{name,total}]
  lastSeen: new Map(),        // cooldown theo người
  entitlements: new Map(),    // quyền lợi quà khi chưa có tên trong hàng
};

function pushEventSafe(fn) { try { fn(); } catch (e) { console.error("[queue]", e); } }

function enqueue(tiktokUser, name) {
  const n = String(name || "").trim().replace(/^@/, "");
  if (!validName(n)) return { ok: false, reason: "invalid_name" };
  if (state.pending.some((p) => p.tiktokUser === tiktokUser) || (state.current && state.current.tiktokUser === tiktokUser))
    return { ok: false, reason: "already_queued" };
  const cd = state.pending.find((p) => p.name.toLowerCase() === n.toLowerCase());
  if (cd) return { ok: false, reason: "name_in_queue" };
  const coolMs = CFG.cooldownSeconds * 1000;
  if (Date.now() - (state.lastSeen.get(tiktokUser) || 0) < coolMs) return { ok: false, reason: "cooldown" };
  if (state.pending.length >= CFG.queueMax) return { ok: false, reason: "queue_full" };
  state.lastSeen.set(tiktokUser, Date.now());
  const item = { tiktokUser, name: n, aura: [], jump: false };
  const ent = state.entitlements.get(tiktokUser);
  if (ent && ent.length) {
    while (ent.length) { const a = ent.shift(); applyEntitlement(item, a); }
    if (!ent.length) state.entitlements.delete(tiktokUser);
  }
  item.jump ? state.pending.unshift(item) : state.pending.push(item);
  emit("queue", previewList());
  if (!state.current && !state.paused) startNext();
  return { ok: true };
}
function applyEntitlement(item, action) {
  if (action === "jumpQueue") item.jump = true;
  else item.aura.push(action);
}

function onGift(tiktokUser, tier) {
  const action = { small: "sparkle", medium: "bigAura", large: "jumpQueue" }[tier] || "sparkle";
  const inTurn = state.current && state.current.tiktokUser === tiktokUser;
  const queued = state.pending.find((p) => p.tiktokUser === tiktokUser);
  if (inTurn) {
    // không cắt ngang người đang diễn: aura gắn ngay vào người đang đi sàn là hợp lệ (quà cho MC hiện tại)
    if (action === "jumpQueue") state.current.aura.push("star");
    else state.current.aura.push(action);
    emit("aura", { who: state.current.name, kind: action === "bigAura" ? "ring" : action });
  } else if (queued) {
    if (action === "jumpQueue") {
      state.pending.splice(state.pending.indexOf(queued), 1);
      state.pending.unshift(queued); queued.jump = true;
      emit("queue", previewList());
    } else queued.aura.push(action);
  } else {
    const arr = state.entitlements.get(tiktokUser) || [];
    arr.push(action); state.entitlements.set(tiktokUser, arr);
  }
  emit("gift", { user: tiktokUser, tier });
}

async function startNext() {
  const item = state.pending.shift();
  if (!item) { emit("idle", {}); return; }
  emit("queue", previewList());
  const user = await resolveUser(item.name).catch(() => null);
  if (!user) { console.log("[queue] skip unknown:", item.name); return startNext(); }   // không tồn tại -> người kế tiếp
  const outfit = await buildOutfit(user).catch(() => null);
  if (!outfit) { console.log("[queue] api fail:", item.name); return startNext(); }     // API lỗi -> bỏ qua, không treo sân khấu
  state.current = { ...outfit, tiktokUser: item.tiktokUser, aura: item.aura, jump: item.jump, startedAt: Date.now(), phase: "walk", eventId: ++evSeq };
  emit("turn", publicTurn(state.current));
  schedulePhases();
}
function schedulePhases() {
  const cur = state.current; if (!cur) return;
  setTimeout(() => { if (state.current === cur) { cur.phase = "judge"; emit("phase", { phase: "judge", eventId: cur.eventId }); } }, CFG.turnSeconds * 1000);
  setTimeout(() => { if (state.current === cur) { cur.phase = "exit";  emit("phase", { phase: "exit",  eventId: cur.eventId }); } }, (CFG.turnSeconds + CFG.judgeSeconds) * 1000);
  setTimeout(() => { if (state.current === cur) finish(false); }, (CFG.turnSeconds + CFG.judgeSeconds + CFG.exitSeconds) * 1000);
}
function finish(skipped) {
  const cur = state.current; if (!cur) return;
  if (cur.pricedCount > 0) {
    state.top.push({ name: cur.name, total: cur.total });
    state.top.sort((a, b) => b.total - a.total); state.top = state.top.slice(0, 10);
    emit("top", state.top);
  }
  emit("turnEnd", { who: cur.name, skipped: !!skipped });
  state.current = null;
  if (!state.paused) setImmediate(startNext);
}
function previewList() {
  return state.pending.slice(0, 10).map((p) => ({ name: p.name, user: p.tiktokUser, jump: p.jump }));
}

/* ======================== TIKTOK CONNECTOR ======================= */
let tkClient = null;
async function connectTikTok(uniqueId) {
  if (tkClient) { try { tkClient.disconnect(); } catch {} tkClient = null; }
  const mod = await import("tiktok-live-connector").catch((e) => { console.error("import tiktok-live-connector fail:", e.message); return null; });
  if (!mod) return { ok: false, reason: "lib_missing" };
  const Cls = mod.TikTokLiveConnection || mod.default?.TikTokLiveConnection;
  if (!Cls) return { ok: false, reason: "no_TikTokLiveConnection (cần tiktok-live-connector >= 2.x)" };
  const client = new Cls(String(uniqueId).replace(/^@/, ""));
  client.on("connected", (s) => console.log("[tiktok] connected room", s && s.roomId));
  client.on("disconnected", () => { console.log("[tiktok] disconnected, retry 5s"); setTimeout(() => client.connect().catch(() => {}), 5000); });
  client.on("error", (e) => console.log("[tiktok] error", e && e.message ? e.message : String(e)));
  client.on("chat", (m) => {
    const raw = String(m.content || "").trim();
    const cmd = /^!rb\s+(.+)$/i.exec(raw);
    const name = (cmd ? cmd[1] : raw).trim();
    if (!name) return;
    const r = enqueue(m.user && (m.user.nickname || String(m.user.id)), name);
    console.log(`[chat] "${raw}" -> ${r.ok ? "queued " + name : r.reason}`);
  });
  // Quà combo/streak: CHỈ tính khi streak kết thúc (message có trường streakEnd), tránh tính trùng.
  client.on("gift", (g) => {
    const repeat = Number(g.repeatCount || 1);
    const ended = g.streakEnd !== undefined && g.streakEnd !== null;
    if (repeat > 1 && !ended) return;
    const nm = String(g.name || "").toLowerCase();
    const def = CFG.gifts.find((x) => x.match.some((k) => nm.includes(k)) || String(x.giftId || "") === String(g.giftId || ""));
    if (!def) return;
    onGift(g.user && (g.user.nickname || String(g.user.id)), def.tier);
    console.log(`[gift] ${nm} x${Number(g.totalValue || repeat)} -> ${def.tier}`);
  });
  client.connect().then(() => { tkClient = client; }).catch((e) => console.log("[tiktok] connect fail", e.message));
  return { ok: true };
}

/* ============================ HTTP ============================== */
const isLocal = (ip) => ["127.0.0.1", "::1", "::ffff:127.0.0.1"].includes(ip);
const hits = new Map();
function limited(ip) {
  const now = Date.now(), arr = (hits.get(ip) || []).filter((t) => now - t < 60000);
  arr.push(now); hits.set(ip, arr); return arr.length > CFG.rateLimitPerMinute;
}
function publicTurn(cur) {
  if (!cur) return null;
  return {
    eventId: cur.eventId, name: cur.name, userId: cur.userId, image: cur.image,
    total: cur.total, hasUnknownPrice: cur.hasUnknownPrice, pricedCount: cur.pricedCount,
    gate: cur.total >= CFG.heavenThreshold ? "heaven" : "hell",
    colors: cur.colors, aura: cur.aura.slice(), phase: cur.phase,
    assets: cur.assets.map((a) => ({ name: a.name, type: a.type, price: a.price, status: a.status })),
  };
}
function send(res, code, obj) { res.writeHead(code, { "Content-Type": "application/json; charset=utf-8", "Access-Control-Allow-Origin": "*" }); res.end(JSON.stringify(obj)); }

const logs = [];
const origLog = console.log;
console.log = (...a) => { logs.push(new Date().toISOString().slice(11, 19) + " " + a.join(" ")); if (logs.length > 200) logs.shift(); origLog(...a); };

const server = http.createServer(async (req, res) => {
  const u = new URL(req.url, "http://x"); const ip = req.socket.remoteAddress || "";
  const seg = u.pathname.split("/").filter(Boolean);
  try {
    if (seg[0] === "admin") {
      if (!isLocal(ip)) return send(res, 403, { error: "admin only on localhost" });
      if (req.method === "GET") { res.writeHead(200, { "Content-Type": "text/html; charset=utf-8" }); return res.end(fs.readFileSync(path.join(__dirname, "admin.html"))); }
      if (seg[1] === "logs") return send(res, 200, logs);
      if (req.method === "POST") {
        const b = await readBody(req);
        if (seg[1] === "simulateChat") return send(res, 200, enqueue(b.user || "sim", b.name || ""));
        if (seg[1] === "simulateGift") { onGift(b.user || "sim", b.tier || "small"); return send(res, 200, { ok: true }); }
        if (seg[1] === "skip") { finish(true); return send(res, 200, { ok: true }); }
        if (seg[1] === "clear") { state.pending = []; emit("queue", previewList()); return send(res, 200, { ok: true }); }
        if (seg[1] === "pause") { state.paused = !!b.paused; if (!state.paused && !state.current) startNext(); return send(res, 200, { ok: true }); }
        if (seg[1] === "connect") return send(res, 200, await connectTikTok(b.uniqueId || ""));
      }
      return send(res, 400, { error: "bad admin route" });
    }
    if (seg[0] === "api" && seg[1] === "lookup") {
      if (limited(ip)) return send(res, 429, { error: "rate_limited" });
      const name = decodeURIComponent(seg[2] || "");
      if (!validName(name)) return send(res, 400, { error: "invalid_name" });
      const user = await resolveUser(name);
      if (!user) return send(res, 404, { error: "not_found" });
      const o = await buildOutfit(user);
      if (!o) return send(res, 502, { error: "avatar_api" });
      return send(res, 200, o);
    }
    if (seg[0] === "api" && seg[1] === "state") {
      if (u.searchParams.get("k") !== KEY) return send(res, 401, { error: "bad key" });
      const since = Number(u.searchParams.get("c") || 0);
      const ev = events.filter((e) => e.seq > since).slice(-40);
      return send(res, 200, {
        cursor: evSeq, events: ev, paused: state.paused,
        current: publicTurn(state.current), queue: previewList(), top: state.top,
        config: { turnSeconds: CFG.turnSeconds, judgeSeconds: CFG.judgeSeconds, exitSeconds: CFG.exitSeconds, heavenThreshold: CFG.heavenThreshold },
      });
    }
    if (seg[0] === "api" && seg[1] === "health") return send(res, 200, { ok: true, cookie: !!RBX_COOKIE });
    send(res, 404, { error: "not found" });
  } catch (e) { send(res, 500, { error: String(e && e.message || e) }); }
});
function readBody(req) {
  return new Promise((resolve) => {
    let d = ""; req.on("data", (c) => { d += c; if (d.length > 1e5) req.destroy(); });
    req.on("end", () => { try { resolve(JSON.parse(d || "{}")); } catch { resolve({}); } });
  });
}
server.listen(PORT, () => {
  console.log(`relay :${PORT} | key=${KEY} | robloxCookie=${RBX_COOKIE ? "CÓ" : "KHÔNG (giá sẽ là API_BLOCKED)"}`);
  console.log(`stage/game poll: /api/state?k=${KEY}&c=0 | admin(local): http://localhost:${PORT}/admin`);
  if (process.env.TIKTOK_USER) connectTikTok(process.env.TIKTOK_USER);
});

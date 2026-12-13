'use strict';
const http = require('http');
const crypto = require('crypto');
const express = require('express');
const { Server } = require('socket.io');
const { LudoGame } = require('./game');

const PORT = process.env.PORT || 3000;
const app = express();
const server = http.createServer(app);
const io = new Server(server);

app.get('/', (_req, res) => res.send('Ludo Live server is running ✅'));
// Privacy policy linked from the Play Store listing.
app.get('/privacy', (_req, res) => res.sendFile(require('path').join(__dirname, 'privacy.html')));
// AdMob seller verification: this site is the "developer website" on the Play Store listing.
app.get('/app-ads.txt', (_req, res) =>
  res.type('text/plain').send('google.com, pub-6341221648619202, DIRECT, f08c47fec0942fa0\n'));

// STUN lets most players connect directly. Players on strict networks (some mobile
// data / office Wi-Fi) also need a TURN server: pass it as JSON in ICE_SERVERS, e.g.
// ICE_SERVERS='[{"urls":"stun:stun.l.google.com:19302"},{"urls":"turn:your.turn:3478","username":"u","credential":"p"}]'
let iceServers = [{ urls: ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'] }];
// TURN/STUN list from the ICE_SERVERS env var, or from ice-servers.json next to this file.
const iceFile = require('path').join(__dirname, 'ice-servers.json');
const iceSource = process.env.ICE_SERVERS ?? (require('fs').existsSync(iceFile) ? require('fs').readFileSync(iceFile, 'utf8') : null);
if (iceSource) {
  try {
    iceServers = JSON.parse(iceSource);
    console.log(`Using ${iceServers.length} ICE server entries (TURN relay enabled)`);
  } catch {
    console.warn('ICE server config is not valid JSON — using public STUN only');
  }
}
app.get('/config', (_req, res) => res.json({ iceServers }));

/* ---------------- rooms ---------------- */

const rooms = new Map();
const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const SEATS = {
  2: ['red', 'yellow'],
  3: ['red', 'green', 'yellow'],
  4: ['red', 'green', 'yellow', 'blue'],
};

function newCode() {
  let code;
  do {
    code = Array.from({ length: 5 }, () => CODE_CHARS[crypto.randomInt(CODE_CHARS.length)]).join('');
  } while (rooms.has(code));
  return code;
}

function publicState(room) {
  return {
    code: room.code,
    hostId: room.hostId,
    status: room.status,
    players: room.players.map((p) => ({
      id: p.id,
      name: p.name,
      avatar: p.avatar,
      color: p.color,
      connected: p.connected,
      socketId: p.connected ? p.socketId : null,
      mic: p.mic,
      cam: p.cam,
    })),
    game: room.game ? room.game.toJSON() : null,
  };
}

const broadcast = (room) => io.to(room.code).emit('room-state', publicState(room));
const system = (room, text) => io.to(room.code).emit('chat', { system: true, text, ts: Date.now() });
// A player who doesn't act in time (app minimised, walked away) is played for automatically,
// so the others are never stuck waiting.
const TURN_MS = Number(process.env.TURN_MS) || 30 * 1000;
// Once auto-played, a player who still isn't acting gets only this long per step.
const IDLE_MS = Math.min(8 * 1000, TURN_MS);
const nameOf = (room, color) => room.players.find((p) => p.color === color)?.name ?? color;

function clearTimer(room) {
  if (room.timer) clearTimeout(room.timer);
  room.timer = null;
}

function later(room, ms, fn) {
  clearTimer(room);
  room.timer = setTimeout(() => {
    room.timer = null;
    if (rooms.get(room.code) === room) fn();
  }, ms);
}

function ensureHost(room) {
  if (!room.players.some((p) => p.id === room.hostId && p.connected)) {
    const next = room.players.find((p) => p.connected);
    if (next) room.hostId = next.id;
  }
}

function doMove(room, idx) {
  const g = room.game;
  const color = g.current;
  const name = nameOf(room, color);
  const res = g.move(idx);
  const victims = [...new Set(res.captured.map((c) => nameOf(room, c.color)))];
  if (victims.length) system(room, `💥 ${name} captured ${victims.join(' & ')}'s token!`);
  if (res.won) system(room, `🏆 ${name} finished #${g.finished.indexOf(color) + 1}!`);
  else if (res.reachedHome) system(room, `🏠 ${name} got a token home!`);
  afterChange(room);
}

// Called after anything that changes a room. Broadcasts and schedules automatic steps.
function afterChange(room) {
  clearTimer(room);
  const g = room.game;
  if (room.status === 'playing' && g && g.phase === 'over') {
    room.status = 'over';
    system(room, `🎉 Game over! Winner: ${nameOf(room, g.finished[0])}`);
  }
  broadcast(room);
  if (room.status !== 'playing' || !g) return;
  if (!room.players.some((p) => p.connected)) return;

  const cur = room.players.find((p) => p.color === g.current);
  if (!cur || !cur.connected) {
    later(room, 2000, () => {
      system(room, `${cur ? cur.name : g.current} is offline — turn skipped`);
      g.nextTurn();
      afterChange(room);
    });
  } else if (g.phase === 'pass') {
    later(room, 1500, () => {
      g.nextTurn();
      afterChange(room);
    });
  } else if (g.phase === 'move') {
    // Only one real choice (e.g. a single movable token)? Move it automatically.
    const distinct = new Set(g.moves.map((i) => g.tokens[g.current][i]));
    if (distinct.size === 1) later(room, 800, () => doMove(room, g.moves[0]));
    else later(room, cur.idle ? IDLE_MS : TURN_MS, () => autoPlay(room, cur));
  } else if (g.phase === 'roll') {
    later(room, cur.idle ? IDLE_MS : TURN_MS, () => autoPlay(room, cur));
  }
}

// Plays the current player's turn for them after TURN_MS without an action.
function autoPlay(room, cur) {
  const g = room.game;
  if (!g || room.status !== 'playing' || g.current !== cur.color) return;
  if (!cur.idle) system(room, `⏱ ${cur.name} took too long — auto-playing`);
  cur.idle = true;
  if (g.phase === 'roll') {
    const res = g.roll();
    if (res.threeSixes) system(room, `${cur.name} rolled three 6s in a row — turn lost!`);
    return afterChange(room);
  }
  if (g.phase === 'move') {
    // The pawn furthest along: most likely to get home safely.
    const tok = g.tokens[g.current];
    const idx = g.moves.reduce((a, b) => (tok[b] > tok[a] ? b : a));
    doMove(room, idx);
  }
}

/* ---------------- sockets ---------------- */

io.on('connection', (socket) => {
  let room = null;
  let player = null;

  const myTurnGame = () => {
    if (!room || room.status !== 'playing' || !room.game) return null;
    return room.game.current === player.color ? room.game : null;
  };

  socket.on('join', (msg, ack) => {
    if (typeof ack !== 'function') return;
    if (room) return ack({ error: 'Already in a room' });
    const name = String(msg?.name ?? '').trim().slice(0, 20);
    const pid = String(msg?.playerId ?? '').slice(0, 64);
    const avatar = String(msg?.avatar ?? '🙂').slice(0, 8);
    if (!name || !pid) return ack({ error: 'Please enter your name.' });

    let r;
    if (msg?.code) {
      r = rooms.get(String(msg.code).trim().toUpperCase());
      if (!r) return ack({ error: 'Room not found. Check the code.' });
    } else {
      r = { code: newCode(), hostId: pid, status: 'lobby', players: [], game: null, timer: null };
      rooms.set(r.code, r);
    }

    let p = r.players.find((x) => x.id === pid);
    if (p) {
      // Same player coming back (page reload / network drop): take over the seat.
      const oldId = p.connected ? p.socketId : null;
      p.socketId = socket.id;
      p.connected = true;
      p.name = name;
      p.avatar = avatar;
      if (oldId && oldId !== socket.id) {
        io.to(r.code).emit('peer-left', { socketId: oldId });
        io.sockets.sockets.get(oldId)?.disconnect(true);
      }
    } else {
      if (r.status !== 'lobby') return ack({ error: 'This game has already started.' });
      if (r.players.length >= 4) return ack({ error: 'Room is full (4 players max).' });
      p = { id: pid, name, avatar, socketId: socket.id, connected: true, color: null, mic: false, cam: false };
      r.players.push(p);
    }

    room = r;
    player = p;
    ensureHost(room);
    socket.join(room.code);
    ack({ ok: true, code: room.code, iceServers });
    // The newcomer calls everyone already in the room.
    socket.emit('peers', room.players.filter((x) => x !== p && x.connected).map((x) => x.socketId));
    system(room, `${name} joined`);
    afterChange(room);
  });

  socket.on('start', () => {
    if (!room || room.hostId !== player.id || room.status !== 'lobby') return;
    const players = room.players.filter((p) => p.connected);
    if (players.length < 2) return socket.emit('err', 'Need at least 2 players to start.');
    const seats = SEATS[players.length];
    players.forEach((p, i) => (p.color = seats[i]));
    room.game = new LudoGame(seats, crypto.randomInt(seats.length));
    room.status = 'playing';
    system(room, `Game started! ${nameOf(room, room.game.current)} goes first.`);
    afterChange(room);
  });

  socket.on('roll', () => {
    const g = myTurnGame();
    if (!g || g.phase !== 'roll') return;
    player.idle = false;
    const res = g.roll();
    if (res.threeSixes) system(room, `${player.name} rolled three 6s in a row — turn lost!`);
    afterChange(room);
  });

  socket.on('move', (msg) => {
    const g = myTurnGame();
    if (!g || g.phase !== 'move') return;
    const idx = Number(msg?.token);
    if (!g.moves.includes(idx)) return;
    player.idle = false;
    doMove(room, idx);
  });

  socket.on('restart', () => {
    if (!room || room.hostId !== player.id || room.status !== 'over') return;
    clearTimer(room);
    room.players = room.players.filter((p) => p.connected);
    room.players.forEach((p) => (p.color = null));
    room.game = null;
    room.status = 'lobby';
    system(room, 'Back in the lobby — host can start a new game.');
    broadcast(room);
  });

  socket.on('chat', (msg) => {
    if (!room) return;
    const text = String(msg?.text ?? '').trim().slice(0, 300);
    if (!text) return;
    io.to(room.code).emit('chat', { name: player.name, color: player.color, text, ts: Date.now() });
  });

  socket.on('media-state', (msg) => {
    if (!room) return;
    player.mic = !!msg?.mic;
    player.cam = !!msg?.cam;
    broadcast(room);
  });

  // WebRTC signalling relay: offers, answers and ICE candidates between two players.
  socket.on('signal', (msg) => {
    if (!room || typeof msg?.to !== 'string') return;
    if (!room.players.some((p) => p.connected && p.socketId === msg.to)) return;
    io.to(msg.to).emit('signal', { from: socket.id, data: msg.data });
  });

  socket.on('disconnect', () => {
    if (!room || !player || player.socketId !== socket.id) return;
    socket.to(room.code).emit('peer-left', { socketId: socket.id });
    if (room.status === 'lobby') {
      room.players = room.players.filter((p) => p !== player);
      system(room, `${player.name} left`);
    } else {
      player.connected = false;
      system(room, `${player.name} disconnected`);
    }
    ensureHost(room);

    if (!room.players.some((p) => p.connected)) {
      clearTimer(room);
      const r = room;
      // Keep an empty room around for a while so people can rejoin, then clean up.
      setTimeout(() => {
        if (rooms.get(r.code) === r && !r.players.some((p) => p.connected)) rooms.delete(r.code);
      }, 10 * 60 * 1000);
      return;
    }
    afterChange(room);
  });
});

server.listen(PORT, () => {
  console.log(`Ludo Live running at http://localhost:${PORT}`);
});

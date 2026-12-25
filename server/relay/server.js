'use strict';
// A room relay for Aurora Wood. Text frames are JSON control messages, binary frames are game data.
// The first byte of a binary frame says who gets it (0 is everybody else); the relay puts the sender's number there
// and passes it on unread. When the hero who leads leaves, the one who has been there longest leads. Nothing is stored. The game contains the same relay for one Wi-Fi: scripts/net/lan_relay.gd.
const http = require('node:http');
const crypto = require('node:crypto');
const { WebSocketServer } = require('ws');

const LIMITS = {
  heroes: 4,
  rooms: Number(process.env.MAX_ROOMS || 500),
  connections: Number(process.env.MAX_CONNECTIONS || 2000),
  perAddress: 20,
  frame: 64 * 1024,
  framesPerSecond: 240,
  bytesPerSecond: 512 * 1024,
  silence: 60_000, // the game sends a ping every 15 seconds
  wrongCodes: 12, // for one address in ten minutes
};

function start(port, limits = LIMITS) {
  const rooms = new Map(); // code -> { version, lead, members: Map(number -> socket) }
  const addresses = new Map(); // address -> { open, wrong, since }
  const server = http.createServer((request, response) => {
    response.writeHead(200, { 'content-type': 'text/plain; charset=utf-8' });
    response.end('Aurora Wood relay. Put this address into the game to play together.\n');
  });
  const sockets = new WebSocketServer({ server, maxPayload: limits.frame, perMessageDeflate: false });

  const tell = (socket, message) => socket.readyState === 1 && socket.send(JSON.stringify(message));
  // Godot loses a message that arrives together with the end of the connection, so the end comes a moment later.
  const hangUp = (socket) => { socket.done = true; setTimeout(() => socket.close(1000), 400).unref(); };
  const refuse = (socket, why) => { tell(socket, { t: 'error', why }); leave(socket); hangUp(socket); };
  const visitor = (address) => {
    let entry = addresses.get(address);
    if (!entry) addresses.set(address, entry = { open: 0, wrong: 0, since: Date.now() });
    if (Date.now() - entry.since > 600_000) Object.assign(entry, { wrong: 0, since: Date.now() });
    return entry;
  };

  function freeCode() {
    for (;;) {
      const code = String(crypto.randomInt(100000, 1000000));
      if (!rooms.has(code)) return code;
    }
  }

  function enter(socket, message) {
    const version = String(message.v || '').slice(0, 20);
    if (message.t === 'create') {
      if (rooms.size >= limits.rooms) return refuse(socket, 'The server is full. Try again later');
      const code = freeCode();
      rooms.set(code, { version, lead: 1, members: new Map([[1, socket]]) });
      Object.assign(socket, { code, number: 1 });
      return tell(socket, { t: 'room', room: code, id: 1, peers: [], lead: 1 });
    }
    const guest = visitor(socket.address);
    if (guest.wrong >= limits.wrongCodes) return refuse(socket, 'Too many wrong codes. Wait ten minutes');
    const code = String(message.room || '');
    const room = rooms.get(code);
    if (!room) {
      guest.wrong += 1;
      return refuse(socket, 'There is no party with this code');
    }
    if (room.version !== version) return refuse(socket, `The party plays version ${room.version}, you have ${version}`);
    if (room.members.size >= limits.heroes) return refuse(socket, 'The party is full');
    let number = 1;
    while (room.members.has(number)) number += 1;
    const others = [...room.members.keys()];
    room.members.set(number, socket);
    Object.assign(socket, { code, number });
    tell(socket, { t: 'room', room: code, id: number, peers: others, lead: room.lead });
    for (const other of others) tell(room.members.get(other), { t: 'peer', id: number });
  }

  function leave(socket) {
    const room = rooms.get(socket.code);
    if (!room || room.members.get(socket.number) !== socket) return;
    room.members.delete(socket.number);
    if (room.members.size === 0) return void rooms.delete(socket.code);
    for (const other of room.members.values()) tell(other, { t: 'gone', id: socket.number });
    if (room.lead === socket.number) {
      room.lead = room.members.keys().next().value;
      for (const other of room.members.values()) tell(other, { t: 'lead', id: room.lead });
    }
  }

  function pass(socket, data) {
    const room = rooms.get(socket.code);
    if (!room || data.length < 2) return;
    const target = data[0];
    data[0] = socket.number;
    for (const [number, other] of room.members) {
      // Somebody whose line is stuck misses frames instead of filling the memory.
      if (other !== socket && (target === 0 || target === number) && other.readyState === 1 && other.bufferedAmount < 1024 * 1024) {
        other.send(data, { binary: true });
      }
    }
  }

  sockets.on('connection', (socket, request) => {
    // Hosting services put the real address first in this header. It is only used to count connections.
    const forwarded = process.env.TRUST_PROXY === '1' ? String(request.headers['x-forwarded-for'] || '').split(',')[0].trim() : '';
    socket.address = forwarded || request.socket.remoteAddress || '';
    const guest = visitor(socket.address);
    guest.open += 1;
    Object.assign(socket, { heard: Date.now(), second: 0, frames: 0, bytes: 0 });
    socket.on('error', () => {});
    socket.on('close', () => { guest.open -= 1; leave(socket); });
    if (sockets.clients.size > limits.connections || guest.open > limits.perAddress) return refuse(socket, 'The server is full. Try again later');
    socket.on('message', (data, binary) => {
      if (socket.done) return;
      const now = Date.now();
      socket.heard = now;
      if (now - socket.second > 1000) Object.assign(socket, { second: now, frames: 0, bytes: 0 });
      socket.frames += 1;
      socket.bytes += data.length;
      if (socket.frames > limits.framesPerSecond || socket.bytes > limits.bytesPerSecond) return refuse(socket, 'Too much at once');
      if (binary) return pass(socket, data);
      let message;
      try { message = JSON.parse(data.toString()); } catch { return refuse(socket, 'This is not Aurora Wood'); }
      if (!message || typeof message !== 'object') return refuse(socket, 'This is not Aurora Wood');
      if (!socket.code && (message.t === 'create' || message.t === 'join')) enter(socket, message);
    });
  });

  const sweep = setInterval(() => {
    const now = Date.now();
    for (const socket of sockets.clients) if (now - socket.heard > limits.silence) socket.terminate();
    for (const [address, entry] of addresses) if (entry.open <= 0 && now - entry.since > 600_000) addresses.delete(address);
  }, 5000);
  server.on('close', () => clearInterval(sweep));
  return new Promise((resolve) => server.listen(port, () => resolve({
    port: server.address().port,
    rooms,
    stop: () => { for (const socket of sockets.clients) socket.terminate(); return new Promise((done) => server.close(done)); },
  })));
}

module.exports = { start, LIMITS };
if (require.main === module) {
  start(Number(process.env.PORT || 8910)).then(({ port }) => console.log(`Aurora Wood relay listens on port ${port}`));
}

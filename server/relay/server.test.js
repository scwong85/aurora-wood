'use strict';
const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const WebSocket = require('ws');
const { start, LIMITS } = require('./server.js');

let relay;
beforeEach(async () => { relay = await start(0, { ...LIMITS, wrongCodes: 3, perAddress: 10 }); });
afterEach(() => relay.stop());

function open() {
  const socket = new WebSocket(`ws://127.0.0.1:${relay.port}`);
  const inbox = [];
  const waiting = [];
  socket.on('message', (data, binary) => {
    const item = binary ? data : JSON.parse(data.toString());
    waiting.length ? waiting.shift()(item) : inbox.push(item);
  });
  socket.next = () => inbox.length ? Promise.resolve(inbox.shift()) : new Promise((resolve) => waiting.push(resolve));
  socket.tell = (message) => socket.send(JSON.stringify(message));
  return new Promise((resolve) => socket.on('open', () => resolve(socket)));
}

async function party(size) {
  const heroes = [await open()];
  heroes[0].tell({ t: 'create', v: '1' });
  const room = (await heroes[0].next()).room;
  for (let i = 1; i < size; i += 1) {
    heroes.push(await open());
    heroes[i].tell({ t: 'join', room, v: '1' });
    assert.equal((await heroes[i].next()).id, i + 1);
    for (let j = 0; j < i; j += 1) assert.deepEqual(await heroes[j].next(), { t: 'peer', id: i + 1 });
  }
  return { heroes, room };
}

test('passes frames to everybody or to one, with the number of the sender', async () => {
  const { heroes: [a, b, c], room } = await party(3);
  assert.match(room, /^\d{6}$/);
  b.send(Buffer.from([0, 7, 8]));
  assert.deepEqual([...await a.next()], [2, 7, 8]);
  assert.deepEqual([...await c.next()], [2, 7, 8]);
  a.send(Buffer.from([3, 9]));
  c.send(Buffer.from([2, 5]));
  assert.deepEqual([...await c.next()], [1, 9]);
  assert.deepEqual([...await b.next()], [3, 5]);
});

test('turns away wrong codes, other versions and a fifth hero', async () => {
  const { room } = await party(4);
  const late = await open();
  late.tell({ t: 'join', room, v: '1' });
  assert.match((await late.next()).why, /full/);
  const old = await open();
  old.tell({ t: 'join', room, v: '0' });
  assert.match((await old.next()).why, /version/);
  for (let i = 0; i < 3; i += 1) {
    const lost = await open();
    lost.tell({ t: 'join', room: '1', v: '1' });
    assert.match((await lost.next()).why, /no party/);
  }
  const guesser = await open();
  guesser.tell({ t: 'join', room, v: '1' });
  assert.match((await guesser.next()).why, /Too many/);
});

test('tells the others who left, and hands the lead on', async () => {
  const { heroes: [a, b, c], room } = await party(3);
  b.close();
  assert.deepEqual(await a.next(), { t: 'gone', id: 2 });
  assert.deepEqual(await c.next(), { t: 'gone', id: 2 });
  a.close();
  assert.deepEqual(await c.next(), { t: 'gone', id: 1 });
  assert.deepEqual(await c.next(), { t: 'lead', id: 3 });
  const back = await open();
  back.tell({ t: 'join', room, v: '1' });
  assert.deepEqual(await back.next(), { t: 'room', room, id: 1, peers: [3], lead: 3 });
  back.close();
  assert.deepEqual(await c.next(), { t: 'peer', id: 1 });
  assert.deepEqual(await c.next(), { t: 'gone', id: 1 });
  c.close();
  await new Promise((resolve) => setTimeout(resolve, 50));
  assert.equal(relay.rooms.size, 0);
});

test('survives nonsense and floods', async () => {
  const a = await open();
  a.send('nonsense');
  assert.match((await a.next()).why, /not Aurora/);
  const { heroes: [b] } = await party(1);
  for (let i = 0; i < LIMITS.framesPerSecond + 5; i += 1) b.send(Buffer.from([0, 1]));
  assert.match((await b.next()).why, /Too much/);
});

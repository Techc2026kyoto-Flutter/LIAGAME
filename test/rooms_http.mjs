import assert from 'node:assert/strict';

const {API_URL, ANON_KEY} = process.env;
assert.equal(new URL(API_URL).hostname, '127.0.0.1');
async function post(path, token, body) {
  return fetch(API_URL + path, {
    method: 'POST',
    headers: {
      apikey: ANON_KEY,
      Authorization: 'Bearer ' + token,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(body),
  });
}
async function signup() {
  const response = await post('/auth/v1/signup', ANON_KEY, {});
  assert.equal(response.status, 200);
  const session = await response.json();
  assert.equal(session.user.is_anonymous, true);
  return session.access_token;
}
async function rpc(token, action, params = {}) {
  return post('/rest/v1/rpc/room_action', token, {action, ...params});
}
async function ok(response) {
  const value = await response.json();
  assert.ok(response.ok, JSON.stringify(value));
  return value;
}
const clients = [];
for (let i = 0; i < 32; i++) clients.push(await signup());
assert.equal((await rpc(ANON_KEY, 'create')).ok, false);
const room = await ok(await rpc(clients[0], 'create'));
const id = {room_id_arg: room.room_id};
assert.match(room.code, /^[0-9]{6}$/);
assert.equal(room.admin, true);
assert.equal((await rpc(clients[0], 'start', id)).ok, false);
const arrivals = await Promise.all(clients.slice(1).map(async token => ({
  token, state: await ok(await rpc(token, 'join', {code_arg: room.code})),
})));
assert.equal(arrivals.filter(a => a.state.position === null).length, 29);
const waiting = arrivals.filter(a => a.state.position !== null);
assert.deepEqual(waiting.map(a => a.state.position).sort(), [1, 2]);
assert.equal((await rpc(clients[1], 'start', id)).ok, false);
assert.ok((await ok(await rpc(clients[0], 'start', id))).game_id);
await ok(await rpc(clients[0], 'leave', id));
const promoted = waiting.find(a => a.state.position === 1);
const state = await ok(await rpc(promoted.token, 'state', id));
assert.equal(state.position, null);
assert.equal(state.count, 30);
console.log('32 independent Auth sessions passed concurrent admission and queue promotion.');

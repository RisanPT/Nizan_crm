// Imported first by the screenshot backend (.ux/.backend/server.js). Every outgoing connection that is not to this
// machine is refused, so the copy can never reach the live database, Dropbox, Meta, Timebox, mail, Cloudinary…
// A blocked call fails like a normal network error (connection refused), so the server keeps running.
import http from 'node:http';
import https from 'node:https';
import net from 'node:net';
import tls from 'node:tls';

const LOCAL = new Set(['', 'localhost', '127.0.0.1', '::1', '0.0.0.0']);
const isLocal = (host) => LOCAL.has(String(host ?? '').replace(/^\[|\]$/g, '').toLowerCase());
const seen = new Set();
const note = (host) => {
  if (!seen.has(host)) console.warn(`[shots-guard] blocked a connection to ${host}`);
  seen.add(host);
};

function requestHost(args) {
  const [a, b] = args;
  if (typeof a === 'string' || a instanceof URL) return new URL(String(a)).hostname;
  const o = a && typeof a === 'object' ? a : b && typeof b === 'object' ? b : {};
  return o.hostname ?? o.host ?? 'localhost';
}
const REFUSED = { host: '127.0.0.1', port: 1, path: '/', method: 'GET' };

for (const mod of [http, https]) {
  for (const name of ['request', 'get']) {
    const orig = mod[name];
    mod[name] = function guarded(...args) {
      const host = requestHost(args);
      if (isLocal(host)) return orig.apply(this, args);
      note(host);
      return orig.call(this, { ...REFUSED }, args.find((x) => typeof x === 'function'));
    };
  }
}

function socketHost(args) {
  const [a, b] = args;
  if (a && typeof a === 'object') return a.path ? 'localhost' : a.host ?? 'localhost';
  return typeof b === 'string' ? b : 'localhost';
}
for (const [mod, names] of [[net, ['connect', 'createConnection']], [tls, ['connect']]]) {
  for (const name of names) {
    const orig = mod[name];
    mod[name] = function guarded(...args) {
      const host = socketHost(args);
      if (isLocal(host)) return orig.apply(this, args);
      note(host);
      return orig.call(this, { host: '127.0.0.1', port: 1 }, args.find((x) => typeof x === 'function'));
    };
  }
}

const origFetch = globalThis.fetch;
globalThis.fetch = (input, init) => {
  const host = new URL(typeof input === 'string' || input instanceof URL ? String(input) : input.url).hostname;
  if (isLocal(host)) return origFetch(input, init);
  note(host);
  return Promise.reject(new TypeError(`fetch failed (blocked by shots guard: ${host})`));
};

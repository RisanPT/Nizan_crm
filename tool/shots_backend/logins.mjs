// Signs in every test user (from .ux/.auth/test-users.json) on the local backend copy and saves one Playwright storage
// state per role (.ux/.auth/<role>.json), so tool/shots.mjs opens the web build already signed in as that role.
// The app keeps its session in shared_preferences, which on web is localStorage "flutter.auth_session" holding the
// JSON-encoded string of {token, user}.
//   node _shots_logins.mjs http://localhost:5099/api /path/to/.ux/.auth
import fs from 'node:fs';
import path from 'node:path';

const [api, authDir] = process.argv.slice(2);
if (!/^http:\/\/localhost:\d+\/api$/.test(api ?? '')) {
  console.error('Usage: node _shots_logins.mjs http://localhost:<port>/api <auth dir>  (local backend only)');
  process.exit(2);
}
const origin = `http://localhost:${process.env.SHOTS_PORT || 8765}`;
const creds = JSON.parse(fs.readFileSync(path.join(authDir, 'test-users.json'), 'utf8'));
const ok = [];
const failed = [];
for (const [role, { email, password }] of Object.entries(creds)) {
  const res = await fetch(`${api}/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) });
  if (!res.ok) {
    failed.push(`${role} (${res.status})`);
    continue;
  }
  const session = await res.json();
  const state = { cookies: [], origins: [{ origin, localStorage: [{ name: 'flutter.auth_session', value: JSON.stringify(JSON.stringify(session)) }] }] };
  const file = path.join(authDir, `${role}.json`);
  fs.writeFileSync(file, JSON.stringify(state), { mode: 0o600 });
  ok.push(role);
}
console.log(`• Logins saved for ${ok.length} roles: ${ok.join(', ')}`);
if (failed.length) {
  console.error(`✖ Login failed for: ${failed.join(', ')}`);
  process.exit(1);
}

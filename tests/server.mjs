// للاختبار بس: يقدم التطبيق، ويمرر /rest/v1 لـPostgREST، ويقلد تسجيل الدخول في Supabase
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import crypto from 'node:crypto'; import { execFileSync } from 'node:child_process';
const ROOT = process.argv[2], PORT = +process.argv[3], PG = process.argv[4], SECRET = 'local-test-secret-local-test-secret-123', DBN = process.argv[5];
const b64 = x => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
const sign = p => { const h = b64({ alg: 'HS256', typ: 'JWT' }) + '.' + b64(p); return h + '.' + crypto.createHmac('sha256', SECRET).update(h).digest('base64url'); };
const q = s => "'" + String(s).replace(/'/g, "''") + "'", sql = s => execFileSync('psql', ['-qtA', '-d', DBN, '-c', s], { encoding: 'utf8' }).trim();
const H = p => crypto.createHash('sha256').update(p).digest('hex');
const user = id => { const r = JSON.parse(sql(`select json_build_object('id',id,'email',email,'user_metadata',raw_user_meta_data) from auth.users where id=${q(id)}`)); return { ...r, aud: 'authenticated', role: 'authenticated', app_metadata: {}, created_at: '2027-01-01T00:00:00Z' }; };
const session = id => { const e = Math.floor(Date.now() / 1000) + 3600; return { access_token: sign({ sub: id, role: 'authenticated', aud: 'authenticated', exp: e }), token_type: 'bearer', expires_in: 3600, expires_at: e, refresh_token: 'r.' + id, user: user(id) }; };
const T = { html: 'text/html', js: 'text/javascript', json: 'application/json', webmanifest: 'application/manifest+json', png: 'image/png', woff2: 'font/woff2' };
http.createServer((q0, s) => { let B = []; q0.on('data', d => B.push(d)).on('end', () => { const body = Buffer.concat(B), u = new URL(q0.url, 'http://x'), J = (c, o) => { s.writeHead(c, { 'content-type': 'application/json' }); s.end(o === undefined ? '' : JSON.stringify(o)); };
  try {
    if (u.pathname.startsWith('/rest/v1/')) { const h = { ...q0.headers, host: 'x' }; if (!/^Bearer ey/.test(h.authorization || '')) delete h.authorization; const p = http.request({ port: PG, path: u.pathname.slice(8) + u.search, method: q0.method, headers: h }, r => { s.writeHead(r.statusCode, r.headers); r.pipe(s); }); p.on('error', () => J(503, {})); return p.end(body); }
    if (u.pathname.startsWith('/auth/v1/')) { const a = u.pathname.slice(9), d = body.length ? JSON.parse(body) : {}, tok = () => JSON.parse(Buffer.from(q0.headers.authorization.split('.')[1], 'base64url')).sub;
      if (a === 'signup') { if (sql(`select 1 from auth.users where email=${q(d.email)}`)) return J(422, { code: 'user_already_exists', error_code: 'user_already_exists', msg: 'User already registered' }); return J(200, session(sql(`insert into auth.users(email,encrypted_password,raw_user_meta_data) values (${q(d.email)},${q(H(d.password))},${q(JSON.stringify(d.data || {}))}) returning id`))); }
      if (a === 'token' && u.searchParams.get('grant_type') === 'password') { const id = sql(`select id from auth.users where email=${q(d.email)} and encrypted_password=${q(H(d.password))}`); return id ? J(200, session(id)) : J(400, { code: 'invalid_credentials', error_code: 'invalid_credentials', msg: 'Invalid login credentials' }); }
      if (a === 'token') return J(200, session(d.refresh_token.slice(2)));
      if (a === 'user' && q0.method === 'PUT') { sql(`update auth.users set raw_user_meta_data=raw_user_meta_data||${q(JSON.stringify(d.data || {}))} where id=${q(tok())}`); return J(200, user(tok())); }
      if (a === 'user') return J(200, user(tok())); if (a === 'logout') return J(204); return J(404, {}); }
    let f = path.join(ROOT, decodeURIComponent(u.pathname.replace(/^\/almudammer/, ''))); if (!f.startsWith(ROOT)) return J(403, {}); if (f.endsWith('/')) f += 'index.html';
    if (u.pathname.endsWith('/config.js')) { s.writeHead(200, { 'content-type': T.js }); return s.end(`window.ALM_CONFIG={url:location.origin,key:'sb_publishable_test'}`); }
    fs.readFile(f, (e, x) => { if (e) return J(404, {}); s.writeHead(200, { 'content-type': T[f.split('.').pop()] || 'text/plain' }); s.end(x); });
  } catch (e) { J(500, { msg: String(e) }); } }); }).listen(PORT, () => console.log('ready'));

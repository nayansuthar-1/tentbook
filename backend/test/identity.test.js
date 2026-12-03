import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Pool } from 'pg';
import { hashPassword, verifyPassword } from '../src/password.js';
import { migrate } from '../src/migrate.js';
import { createServer } from '../src/service.js';
import { withShop } from '../src/db.js';

test('password hashes verify and reject another password', async () => {
  const hash = await hashPassword('a strong test password');
  assert.equal(await verifyPassword('a strong test password', hash), true);
  assert.equal(await verifyPassword('another password', hash), false);
});

test('admin identity, refresh rotation, audits, catalog and two-shop RLS', { skip: !process.env.TEST_DATABASE_URL }, async () => {
  const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL });
  let server;
  try {
    await migrate(pool);
    await migrate(pool); // migrations are repeatable
    const email = `${randomUUID()}@example.test`;
    const password = 'phase three integration password';
    const adminId = (await pool.query(
      "INSERT INTO admin_users (email, password_hash, role) VALUES ($1, $2, 'super_admin') RETURNING id",
      [email, await hashPassword(password)],
    )).rows[0].id;
    const app = createServer({ pool, config: { secret: 'test-access-secret-with-more-than-32-bytes', allowedOrigins: [] } });
    server = app.listen(0);
    const base = `http://127.0.0.1:${server.address().port}`;
    const request = async (path, method = 'GET', body, token) => {
      const response = await fetch(`${base}${path}`, {
        method,
        headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(token ? { authorization: `Bearer ${token}` } : {}) },
        body: body ? JSON.stringify(body) : undefined,
      });
      return { status: response.status, body: response.status === 204 ? null : await response.json() };
    };

    assert.equal((await request('/v1/admin/me')).status, 401);
    assert.equal((await request('/v1/admin/auth/login', 'POST', { email, password: 'wrong' })).status, 401);
    assert.equal((await request('/v1/admin/auth/login', 'POST', { email: 'missing@example.test', password })).status, 401);
    const login = await request('/v1/admin/auth/login', 'POST', { email, password });
    assert.equal(login.status, 200);
    assert.equal(login.body.admin.id, adminId);
    const access = login.body.accessToken;
    assert.equal((await request('/v1/admin/me', 'GET', undefined, access)).status, 200);
    assert.equal((await request('/v1/admin/shops', 'POST', { shopName: '', ownerName: 'Owner', phone: '9876543210' }, access)).status, 400);
    assert.equal((await request('/v1/admin/shops', 'POST', { shopName: 'Bad Phone', ownerName: 'Owner', phone: '-------' }, access)).status, 400);

    const suffix = randomUUID().slice(0, 8);
    const firstName = `Shop A ${suffix}`;
    const secondName = `Shop B ${suffix}`;
    const createShop = (name, district) => request('/v1/admin/shops', 'POST', { shopName: name, ownerName: 'Owner', phone: '9876543210', district }, access);
    const first = await createShop(firstName, 'Jaipur');
    const second = await createShop(secondName, 'Jodhpur');
    assert.equal(first.status, 201);
    assert.equal(second.status, 201);
    const a = first.body.shop.id;
    const b = second.body.shop.id;
    assert.notEqual(a, b);
    assert.equal((await request(`/v1/admin/shops/${a}`, 'GET', undefined, access)).body.shop.shopName, firstName);
    assert.equal((await request('/v1/admin/shops/not-a-uuid', 'GET', undefined, access)).status, 400);
    const search = await request(`/v1/admin/shops?q=${encodeURIComponent(firstName)}&district=Jaipur`, 'GET', undefined, access);
    assert.equal(search.status, 200);
    assert.equal(search.body.total, 1);
    assert.equal(search.body.shops[0].id, a);
    const firstPage = await request(`/v1/admin/shops?q=${suffix}&limit=1&page=1`, 'GET', undefined, access);
    const secondPage = await request(`/v1/admin/shops?q=${suffix}&limit=1&page=2`, 'GET', undefined, access);
    assert.equal(firstPage.body.total, 2);
    assert.equal(firstPage.body.shops.length, 1);
    assert.equal(secondPage.body.shops.length, 1);
    assert.notEqual(firstPage.body.shops[0].id, secondPage.body.shops[0].id);
    assert.equal((await request('/v1/admin/shops?page=0', 'GET', undefined, access)).status, 400);
    assert.equal((await request(`/v1/admin/shops?q=${encodeURIComponent(firstName)}&district=Jodhpur`, 'GET', undefined, access)).body.total, 0);
    const edited = await request(`/v1/admin/shops/${a}`, 'PATCH', { ownerName: 'Updated Owner', town: 'Amber' }, access);
    assert.equal(edited.status, 200);
    assert.equal(edited.body.shop.ownerName, 'Updated Owner');
    assert.equal(edited.body.shop.town, 'Amber');
    assert.equal((await request(`/v1/admin/shops/${a}`, 'PATCH', {}, access)).status, 400);
    assert.equal((await request(`/v1/admin/shops/${a}`, 'PATCH', { shopName: '' }, access)).status, 400);
    assert.equal((await request(`/v1/admin/shops/${randomUUID()}`, 'PATCH', { town: 'Missing' }, access)).status, 404);
    const note = await request(`/v1/admin/shops/${a}/notes`, 'POST', { note: 'Prefers a morning call', ticketStatus: 'open' }, access);
    assert.equal(note.status, 201);
    assert.equal(note.body.note.note, 'Prefers a morning call');
    assert.equal((await request(`/v1/admin/shops/${a}/notes`, 'GET', undefined, access)).body.notes.length, 1);
    assert.equal((await request(`/v1/admin/shops/${b}/notes`, 'GET', undefined, access)).body.notes.length, 0);
    assert.equal((await request(`/v1/admin/shops/${a}/notes`, 'POST', { note: '   ' }, access)).status, 400);

    const supportEmail = `${randomUUID()}@example.test`;
    await pool.query("INSERT INTO admin_users (email, password_hash, role) VALUES ($1, $2, 'support_sales')", [supportEmail, await hashPassword(password)]);
    const support = await request('/v1/admin/auth/login', 'POST', { email: supportEmail, password });
    assert.equal(support.status, 200);
    assert.equal((await request('/v1/admin/shops', 'POST', { shopName: 'Denied', ownerName: 'Owner', phone: '9876543210' }, support.body.accessToken)).status, 403);
    assert.equal((await request(`/v1/admin/shops/${a}`, 'GET', undefined, support.body.accessToken)).status, 200);
    assert.equal((await request(`/v1/admin/shops/${a}`, 'PATCH', { town: 'Amer' }, support.body.accessToken)).status, 200);
    assert.equal((await request(`/v1/admin/shops/${a}/notes`, 'POST', { note: 'Support follow-up' }, support.body.accessToken)).status, 201);

    const customerId = randomUUID();
    await withShop(pool, a, (client) => client.query(
      'INSERT INTO customers (id, shop_id, name) VALUES ($1, $2, $3)', [customerId, a, 'Alice'],
    ));
    assert.equal((await withShop(pool, a, (client) => client.query('SELECT * FROM customers WHERE id = $1', [customerId]))).rowCount, 1);
    assert.equal((await withShop(pool, b, (client) => client.query('SELECT * FROM customers WHERE id = $1', [customerId]))).rowCount, 0);
    await assert.rejects(withShop(pool, a, (client) => client.query(
      'INSERT INTO customers (id, shop_id, name) VALUES ($1, $2, $3)', [randomUUID(), b, 'Wrong shop'],
    )), /row-level security policy/);
    assert.equal((await withShop(pool, b, (client) => client.query('SELECT count(*) FROM customers'))).rows[0].count, '0');
    assert.equal((await withShop(pool, a, (client) => client.query('SELECT count(*) FROM customers'))).rows[0].count, '1');

    const seed = await withShop(pool, a, (client) => client.query('SELECT name FROM master_items ORDER BY sort_order'));
    assert.ok(seed.rowCount >= 12);
    const audit = await pool.query("SELECT count(*) FROM admin_audit_logs WHERE admin_user_id = $1 AND action = 'shop.create'", [adminId]);
    assert.equal(audit.rows[0].count, '2');
    const updateAudit = await pool.query("SELECT details FROM admin_audit_logs WHERE admin_user_id = $1 AND action = 'shop.update'", [adminId]);
    assert.deepEqual(updateAudit.rows[0].details.fields, ['ownerName', 'town']);

    const refresh = await request('/v1/admin/auth/refresh', 'POST', { refreshToken: login.body.refreshToken });
    assert.equal(refresh.status, 200);
    assert.notEqual(refresh.body.refreshToken, login.body.refreshToken);
    assert.equal((await request('/v1/admin/auth/refresh', 'POST', { refreshToken: login.body.refreshToken })).status, 401);
    assert.equal((await request('/v1/admin/auth/logout', 'POST', { refreshToken: refresh.body.refreshToken })).status, 204);
    assert.equal((await request('/v1/admin/auth/refresh', 'POST', { refreshToken: refresh.body.refreshToken })).status, 401);
  } finally {
    if (server) await new Promise((resolve) => server.close(resolve));
    await pool.end();
  }
});

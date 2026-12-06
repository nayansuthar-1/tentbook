import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import test from 'node:test';
import { Pool } from 'pg';
import { hashPassword } from '../src/password.js';
import { migrate } from '../src/migrate.js';
import { createServer } from '../src/service.js';

test('PIN sessions enforce shop, role, assignment and deactivation',
  { skip: !process.env.TEST_DATABASE_URL }, async () => {
    const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL });
    let server;
    try {
      await migrate(pool);
      const email = `${randomUUID()}@example.test`;
      const password = 'phase fifteen test password';
      await pool.query(`INSERT INTO admin_users (email,password_hash,role)
        VALUES ($1,$2,'super_admin')`, [email, await hashPassword(password)]);
      server = createServer({ pool, config: {
        secret: 'phase-fifteen-test-access-secret-32-bytes', allowedOrigins: [],
      } }).listen(0);
      const base = `http://127.0.0.1:${server.address().port}`;
      const request = async (path, method = 'GET', body, headers = {}) => {
        const response = await fetch(`${base}${path}`, { method,
          headers: { ...(body ? { 'content-type': 'application/json' } : {}),
            ...headers }, body: body ? JSON.stringify(body) : undefined });
        return { status: response.status,
          body: response.status === 204 ? null : await response.json() };
      };
      const adminLogin = await request('/v1/admin/auth/login', 'POST',
        { email, password });
      const admin = { authorization: `Bearer ${adminLogin.body.accessToken}` };
      const shop = async (name) => (await request('/v1/admin/shops', 'POST',
        { shopName: name, ownerName: 'Owner', phone: '9876543210' }, admin))
        .body.shop.id;
      const shopA = await shop('Staff A');
      const shopB = await shop('Staff B');
      const keyFor = async (id) => (await request(
        `/v1/admin/shops/${id}/licenses`, 'POST', {
          licenseType: 'lifetime',
          startsAt: new Date(Date.now() - 86400000).toISOString(),
          expiresAt: null, graceDays: 7,
        }, admin)).body.licenseKey;
      const keyA = await keyFor(shopA);
      const keyB = await keyFor(shopB);
      for (const [key, device] of [[keyA, 'staff-device-a'],
        [keyB, 'staff-device-b']]) {
        assert.equal((await request('/v1/licenses/activate', 'POST', {
          licenseKey: key, phone: '9876543210', deviceId: device,
          platform: 'android',
        })).body.valid, true);
      }
      const licenseA = { authorization: `License ${keyA}`,
        'x-device-id': 'staff-device-a' };
      const licenseB = { authorization: `License ${keyB}`,
        'x-device-id': 'staff-device-b' };
      assert.equal((await request('/v1/app/staff/bootstrap', 'POST',
        { pin: '123456' }, licenseA)).status, 201);
      assert.equal((await request('/v1/app/staff/bootstrap', 'POST',
        { pin: '123456' }, licenseA)).status, 409);
      const roster = await request('/v1/app/staff', 'GET', undefined, licenseA);
      const ownerId = roster.body.staff[0].id;
      assert.equal((await request('/v1/app/staff/login', 'POST',
        { staffId: ownerId, pin: '000000' }, licenseA)).status, 401);
      const ownerLogin = await request('/v1/app/staff/login', 'POST',
        { staffId: ownerId, pin: '123456' }, licenseA);
      assert.equal(ownerLogin.status, 200);
      const owner = { ...licenseA, 'x-staff-token': ownerLogin.body.token };
      assert.equal((await request('/v1/app/staff', 'POST',
        { name: 'Worker', phone: null, role: 'staff', pin: '654321' },
        licenseA)).status, 401);
      const created = await request('/v1/app/staff', 'POST',
        { name: 'Worker', phone: null, role: 'staff', pin: '654321' }, owner);
      assert.equal(created.status, 201);
      const workerId = created.body.staff.id;
      const workerLogin = await request('/v1/app/staff/login', 'POST',
        { staffId: workerId, pin: '654321' }, licenseA);
      const worker = { ...licenseA, 'x-staff-token': workerLogin.body.token };
      assert.equal((await request('/v1/app/profile', 'GET', undefined,
        worker)).status, 403);
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined,
        worker)).status, 403);
      assert.equal((await request('/v1/app/activity', 'GET', undefined,
        worker)).status, 403);
      assert.equal((await request('/v1/app/staff/login', 'POST',
        { staffId: workerId, pin: '654321' }, licenseB)).status, 401);
      const customerId = randomUUID();
      const bookingId = randomUUID();
      const itemId = randomUUID();
      await pool.query(`INSERT INTO customers (id,shop_id,name)
        VALUES ($1,$2,'Customer')`, [customerId, shopA]);
      await pool.query(`INSERT INTO bookings (id,shop_id,customer_id,event_type,
        event_start_date,event_end_date,status) VALUES
        ($1,$2,$3,'wedding','2026-12-10','2026-12-11','confirmed')`,
      [bookingId, shopA, customerId]);
      await pool.query(`INSERT INTO booking_items
        (id,shop_id,booking_id,one_off_name,unit,quantity,rate_rupees,
        loss_charge_rupees,pricing_mode) VALUES
        ($1,$2,$3,'Chair','piece',10,20,30,'per_event')`,
      [itemId, shopA, bookingId]);
      const dispatch = { entityType: 'dispatch', id: randomUUID(),
        baseVersion: 0, operation: 'upsert', data: {
          bookingId, staffName: 'Worker', customerRepresentative: 'Client',
          proofImagePath: null, dispatchedAt: new Date().toISOString(),
          lines: [{ id: randomUUID(), bookingItemId: itemId, quantity: 10 }],
        } };
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [dispatch] }, worker)).status, 403);
      assert.equal((await request(
        `/v1/app/bookings/${bookingId}/assignments/${workerId}`,
        'PUT', undefined, owner)).status, 204);
      const assigned = await request('/v1/app/staff/assigned', 'GET',
        undefined, worker);
      assert.equal(assigned.body.bookings.length, 1);
      assert.equal(JSON.stringify(assigned.body).includes('rateRupees'), false);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [dispatch] }, worker)).body.results[0].status, 'applied');
      const actor = await pool.query(`SELECT staff_id FROM dispatch_records
        WHERE shop_id=$1 AND id=$2`, [shopA, dispatch.id]);
      assert.equal(actor.rows[0].staff_id, workerId);
      const activity = await request('/v1/app/activity', 'GET', undefined,
        owner);
      assert.equal(activity.body.activity.some((row) =>
        row.action === 'dispatch_records.insert' &&
        row.staffName === 'Worker'), true);
      assert.equal((await request(`/v1/app/staff/${workerId}`, 'PATCH',
        { isActive: false }, owner)).status, 200);
      assert.equal((await request('/v1/app/staff/assigned', 'GET',
        undefined, worker)).status, 403);
      assert.equal((await request('/v1/app/staff/me/pin', 'PATCH',
        { currentPin: '123456', newPin: '111111' }, owner)).status, 204);
      assert.equal((await request('/v1/app/activity', 'GET', undefined,
        owner)).status, 403);
      assert.equal((await request('/v1/app/staff/login', 'POST',
        { staffId: ownerId, pin: '123456' }, licenseA)).status, 401);
      assert.equal((await request('/v1/app/staff/login', 'POST',
        { staffId: ownerId, pin: '111111' }, licenseA)).status, 200);
    } finally {
      if (server) await new Promise((resolve) => server.close(resolve));
      await pool.end();
    }
  });

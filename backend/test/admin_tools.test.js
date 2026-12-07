import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { Pool } from 'pg';
import { hashPassword } from '../src/password.js';
import { migrate } from '../src/migrate.js';
import { createServer } from '../src/service.js';

const digest = (value) => createHash('sha256').update(value).digest('hex');

test('Phase 17 admin tools enforce roles, targets and audit history',
  { skip: !process.env.TEST_DATABASE_URL }, async () => {
    const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL });
    let server;
    try {
      await migrate(pool);
      const password = 'phase 17 integration password';
      const suffix = randomUUID().slice(0, 8);
      const superEmail = `phase17-super-${suffix}@example.test`;
      const supportEmail = `phase17-support-${suffix}@example.test`;
      for (const [email, role] of [[superEmail, 'super_admin'], [supportEmail, 'support_sales']]) {
        await pool.query('INSERT INTO admin_users (email, password_hash, role) VALUES ($1, $2, $3)',
          [email, await hashPassword(password), role]);
      }
      server = createServer({ pool, config: {
        secret: 'phase-17-test-secret-with-at-least-32-bytes', allowedOrigins: [],
      } }).listen(0);
      const base = `http://127.0.0.1:${server.address().port}`;
      const request = async (path, method = 'GET', body, token, extra = {}) => {
        const response = await fetch(`${base}${path}`, { method,
          headers: { ...(body ? { 'content-type': 'application/json' } : {}),
            ...(token ? { authorization: `Bearer ${token}` } : {}), ...extra },
          body: body ? JSON.stringify(body) : undefined });
        return { status: response.status,
          body: response.status === 204 ? null : await response.json() };
      };
      const signIn = async (email) => (await request('/v1/admin/auth/login', 'POST',
        { email, password })).body.accessToken;
      const admin = await signIn(superEmail);
      const support = await signIn(supportEmail);
      const createShop = async (name) => {
        const response = await request('/v1/admin/shops', 'POST',
          { shopName: name, ownerName: 'Owner', phone: '9876543210' }, admin);
        assert.equal(response.status, 201);
        return response.body.shop.id;
      };
      const first = await createShop(`Phase 17 A ${suffix}`);
      const second = await createShop(`Phase 17 B ${suffix}`);

      assert.equal((await request('/v1/admin/dashboard', 'GET', undefined, support)).status, 200);
      assert.equal((await request('/v1/admin/support/tickets', 'GET', undefined, support)).status, 200);
      await request(`/v1/admin/shops/${first}/notes`, 'POST',
        { note: 'Needs a call', ticketStatus: 'open' }, support);
      let tickets = await request('/v1/admin/support/tickets?status=open', 'GET', undefined, support);
      assert.ok(tickets.body.tickets.some((ticket) => ticket.shopId === first));
      await request(`/v1/admin/shops/${first}/notes`, 'POST',
        { note: 'Issue resolved', ticketStatus: 'resolved' }, support);
      tickets = await request('/v1/admin/support/tickets?status=resolved', 'GET', undefined, support);
      assert.ok(tickets.body.tickets.some((ticket) => ticket.shopId === first));
      assert.equal((await request('/v1/admin/support/tickets?status=bad', 'GET', undefined, support)).status, 400);

      const catalogInput = { name: `Phase 17 tent ${suffix}`, category: 'Tent', unit: 'piece',
        defaultRateRupees: 700, defaultPricingMode: 'per_day', imagePath: null, sortOrder: 950 };
      assert.equal((await request('/v1/admin/catalog', 'POST', catalogInput, support)).status, 403);
      assert.equal((await request('/v1/admin/catalog', 'POST',
        { ...catalogInput, defaultRateRupees: -1 }, admin)).status, 400);
      const created = await request('/v1/admin/catalog', 'POST', catalogInput, admin);
      assert.equal(created.status, 201);
      const catalogId = created.body.item.id;
      assert.equal((await request(`/v1/admin/catalog/${catalogId}`, 'PATCH',
        { defaultRateRupees: 800 }, admin)).body.item.defaultRateRupees, 800);
      assert.equal((await request(`/v1/admin/catalog/${catalogId}/archive`, 'POST', undefined, admin)).status, 200);
      assert.equal((await request(`/v1/admin/catalog/${catalogId}/archive`, 'POST', undefined, admin)).status, 404);
      assert.equal((await request(`/v1/admin/catalog/${catalogId}/restore`, 'POST', undefined, admin)).status, 200);

      assert.equal((await request('/v1/admin/versions/android', 'PUT',
        { minimumVersion: '2.0.0', forceUpdateMessage: 'Update now' }, support)).status, 403);
      assert.equal((await request('/v1/admin/versions/android', 'PUT',
        { minimumVersion: 'bad', forceUpdateMessage: 'Update now' }, admin)).status, 400);
      assert.equal((await request('/v1/admin/versions/android', 'PUT',
        { minimumVersion: '2.0.0', forceUpdateMessage: 'Update now' }, admin)).status, 200);
      assert.ok((await request('/v1/admin/versions', 'GET', undefined, support)).body.versions
        .some((rule) => rule.platform === 'android' && rule.minimumVersion === '2.0.0'));

      const now = new Date(Date.now() - 60_000).toISOString();
      const later = new Date(Date.now() + 3_600_000).toISOString();
      const announcement = { title: `Targeted ${suffix}`, body: 'Maintenance notice',
        startsAt: now, endsAt: later, shopIds: [first] };
      assert.equal((await request('/v1/admin/announcements', 'POST', announcement, support)).status, 403);
      assert.equal((await request('/v1/admin/announcements', 'POST',
        { ...announcement, shopIds: [randomUUID()] }, admin)).status, 400);
      const posted = await request('/v1/admin/announcements', 'POST', announcement, admin);
      assert.equal(posted.status, 201);
      assert.deepEqual(posted.body.announcement.shopIds, [first]);
      const announcementId = posted.body.announcement.id;
      assert.equal((await request(`/v1/admin/announcements/${announcementId}`, 'PATCH',
        { body: 'Maintenance complete' }, admin)).body.announcement.body, 'Maintenance complete');

      const deviceId = `device-${suffix}`;
      const keyA = `TB-${suffix.toUpperCase()}-BBBBBBBB-CCCCCCCC-DDDDDDDD`;
      const keyB = `TB-${suffix.toUpperCase()}-BBBBBBBB-CCCCCCCC-EEEEEEEE`;
      for (const [shopId, key] of [[first, keyA], [second, keyB]]) {
        const license = await pool.query(`INSERT INTO licenses
          (shop_id, key_hash, license_type, status, starts_at)
          VALUES ($1, $2, 'lifetime', 'active', now() - interval '1 day') RETURNING id`,
        [shopId, digest(key)]);
        await pool.query(`INSERT INTO devices (shop_id, license_id, device_id_hash, platform)
          VALUES ($1, $2, $3, 'android')`,
        [shopId, license.rows[0].id, digest(deviceId)]);
      }
      assert.equal((await request('/v1/app/admin-feed?platform=android')).status, 401);
      const firstFeed = await request('/v1/app/admin-feed?platform=android', 'GET', undefined,
        undefined, { authorization: `License ${keyA}`, 'x-device-id': deviceId });
      const secondFeed = await request('/v1/app/admin-feed?platform=android', 'GET', undefined,
        undefined, { authorization: `License ${keyB}`, 'x-device-id': deviceId });
      assert.equal(firstFeed.status, 200);
      assert.equal(secondFeed.status, 200);
      assert.ok(firstFeed.body.catalog.some((item) => item.id === catalogId));
      assert.equal(firstFeed.body.version.minimumVersion, '2.0.0');
      assert.ok(firstFeed.body.announcements.some((item) => item.id === announcementId));
      assert.equal(firstFeed.body.announcements.find((item) => item.id === announcementId).shopIds, undefined);
      assert.ok(!secondFeed.body.announcements.some((item) => item.id === announcementId));
      const licenseRequest = { licenseKey: keyA, phone: '9876543210', deviceId,
        platform: 'android', appVersion: '1.0.0' };
      const outdated = await request('/v1/licenses/check', 'POST', licenseRequest);
      assert.equal(outdated.body.valid, false);
      assert.equal(outdated.body.reason, 'update_required');
      assert.equal((await request('/v1/licenses/check', 'POST',
        { ...licenseRequest, appVersion: '2.0.0' })).body.valid, true);
      const overview = (await request('/v1/admin/dashboard', 'GET', undefined, support)).body;
      assert.ok(overview.totalLicenses >= 2);
      assert.ok(overview.activeLicenses >= 2);
      assert.ok(overview.activatedDevices >= 2);
      assert.ok(Array.isArray(overview.districts));
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined,
        undefined, { authorization: `License ${keyA}`, 'x-device-id': deviceId })).status, 200);
      tickets = await request('/v1/admin/support/tickets?status=resolved', 'GET', undefined, support);
      const firstTicket = tickets.body.tickets.find((ticket) => ticket.shopId === first);
      assert.equal(firstTicket.lastAppVersion, '2.0.0');
      assert.ok(firstTicket.lastSyncAt);
      assert.equal(firstTicket.bookingsCount, 0);
      assert.equal((await request(`/v1/admin/announcements/${announcementId}/archive`, 'POST', undefined, admin)).status, 204);
      assert.ok(!(await request('/v1/app/admin-feed?platform=android', 'GET', undefined,
        undefined, { authorization: `License ${keyA}`, 'x-device-id': deviceId }))
        .body.announcements.some((item) => item.id === announcementId));

      assert.equal((await request('/v1/admin/audit', 'GET', undefined, support)).status, 403);
      const audit = await request('/v1/admin/audit', 'GET', undefined, admin);
      assert.equal(audit.status, 200);
      assert.ok(audit.body.entries.some((entry) => entry.action === 'catalog.create'));
      assert.ok(audit.body.entries.some((entry) => entry.action === 'announcement.archive'));
      await pool.query("DELETE FROM app_versions WHERE platform = 'android' AND minimum_version = '2.0.0'");
    } finally {
      if (server) await new Promise((resolve) => server.close(resolve));
      await pool.end();
    }
  });

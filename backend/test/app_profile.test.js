import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Pool } from 'pg';
import { hashPassword } from '../src/password.js';
import { migrate } from '../src/migrate.js';
import { createServer } from '../src/service.js';

test('activated device edits only its own shop profile and loses access on unbind',
  { skip: !process.env.TEST_DATABASE_URL }, async () => {
    const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL });
    let server;
    try {
      await migrate(pool);
      const email = `${randomUUID()}@example.test`;
      const password = 'phase six test password';
      await pool.query("INSERT INTO admin_users (email, password_hash, role) VALUES ($1, $2, 'super_admin')",
        [email, await hashPassword(password)]);
      server = createServer({ pool, config: { secret: 'test-access-secret-with-more-than-32-bytes', allowedOrigins: [] } }).listen(0);
      const base = `http://127.0.0.1:${server.address().port}`;
      const request = async (path, method = 'GET', body, headers = {}) => {
        const response = await fetch(`${base}${path}`, { method,
          headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...headers },
          body: body ? JSON.stringify(body) : undefined });
        return { status: response.status, body: response.status === 204 ? null : await response.json() };
      };
      const login = await request('/v1/admin/auth/login', 'POST', { email, password });
      const adminHeaders = { authorization: `Bearer ${login.body.accessToken}` };
      const makeShop = async (shopName) => (await request('/v1/admin/shops', 'POST',
        { shopName, ownerName: 'Owner', phone: '9876543210' }, adminHeaders)).body.shop.id;
      const shopId = await makeShop('Profile A');
      const otherShopId = await makeShop('Profile B');
      const past = new Date(Date.now() - 86400000).toISOString();
      const key = (await request(`/v1/admin/shops/${shopId}/licenses`, 'POST',
        { licenseType: 'lifetime', startsAt: past, expiresAt: null, graceDays: 7 }, adminHeaders)).body.licenseKey;
      const deviceId = 'profile-device-123';
      const activation = await request('/v1/licenses/activate', 'POST', {
        licenseKey: key, phone: '9876543210', deviceId, platform: 'android',
      });
      assert.equal(activation.status, 200);
      assert.equal(activation.body.profile.id, shopId);
      assert.equal(activation.body.profile.shopName, 'Profile A');
      const appHeaders = { authorization: `License ${key}`, 'x-device-id': deviceId };
      assert.equal((await request('/v1/app/profile', 'GET', undefined,
        { authorization: `License ${key}`, 'x-device-id': 'wrong-device-123' })).status, 403);
      assert.equal((await request('/v1/app/profile', 'GET', undefined, appHeaders)).body.profile.id, shopId);
      const edited = await request('/v1/app/profile', 'PATCH', {
        shopName: 'Updated A', ownerName: 'Updated Owner', phone: '9999999999',
        address: 'Main Road', gstin: null, upiId: null,
        invoiceFooter: 'Thank you', invoiceTerms: null,
      }, appHeaders);
      assert.equal(edited.status, 200);
      assert.equal(edited.body.profile.shopName, 'Updated A');
      assert.equal((await request('/v1/admin/shops/' + otherShopId, 'GET', undefined, adminHeaders)).body.shop.shopName, 'Profile B');
      assert.equal((await request('/v1/licenses/check', 'POST', {
        licenseKey: key, phone: '9876543210', deviceId, platform: 'android',
      })).body.reason, 'phone_mismatch');
      assert.equal((await request('/v1/licenses/check', 'POST', {
        licenseKey: key, phone: '9999999999', deviceId, platform: 'android',
      })).body.valid, true);
      assert.equal((await request('/v1/app/profile', 'PATCH', {
        shopName: '', ownerName: 'Owner', phone: '9999999999', address: null,
        gstin: null, upiId: null, invoiceFooter: null, invoiceTerms: null,
      }, appHeaders)).status, 400);
      const audit = await pool.query("SELECT count(*)::integer AS count FROM activity_logs WHERE shop_id = $1 AND action = 'profile.update'", [shopId]);
      assert.equal(audit.rows[0].count, 1);
      const licenseId = (await request(`/v1/admin/shops/${shopId}/licenses`, 'GET', undefined, adminHeaders)).body.licenses[0].id;
      const boundDeviceId = (await request(`/v1/admin/shops/${shopId}/licenses`, 'GET', undefined, adminHeaders)).body.licenses[0].devices[0].id;
      assert.equal((await request(`/v1/admin/shops/${shopId}/licenses/${licenseId}/devices/${boundDeviceId}/unbind`,
        'POST', undefined, adminHeaders)).status, 204);
      assert.equal((await request('/v1/app/profile', 'GET', undefined, appHeaders)).status, 403);
    } finally {
      if (server) await new Promise((resolve) => server.close(resolve));
      await pool.end();
    }
  });

import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Pool } from 'pg';
import { hashPassword } from '../src/password.js';
import { migrate } from '../src/migrate.js';
import { createServer } from '../src/service.js';

test('license lifecycle, activation, device transfer and seller ledger',
  { skip: !process.env.TEST_DATABASE_URL }, async () => {
    const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL });
    let server;
    try {
      await migrate(pool);
      const suffix = randomUUID();
      const password = 'phase five test password';
      await pool.query(`INSERT INTO admin_users (email, password_hash, role) VALUES
        ($1, $2, 'super_admin'), ($3, $2, 'support_sales')`,
      [`super-${suffix}@example.test`, await hashPassword(password), `support-${suffix}@example.test`]);
      const app = createServer({ pool, config: { secret: 'test-access-secret-with-more-than-32-bytes', allowedOrigins: [] } });
      server = app.listen(0);
      const base = `http://127.0.0.1:${server.address().port}`;
      const request = async (path, method = 'GET', body, token) => {
        const response = await fetch(`${base}${path}`, {
          method,
          headers: { ...(body ? { 'content-type': 'application/json' } : {}),
            ...(token ? { authorization: `Bearer ${token}` } : {}) },
          body: body ? JSON.stringify(body) : undefined,
        });
        return { status: response.status, body: response.status === 204 ? null : await response.json() };
      };
      const login = async (role) => (await request('/v1/admin/auth/login', 'POST',
        { email: `${role}-${suffix}@example.test`, password })).body.accessToken;
      const superToken = await login('super');
      const supportToken = await login('support');
      const makeShop = async (name) => (await request('/v1/admin/shops', 'POST',
        { shopName: name, ownerName: 'Owner', phone: '9876543210' }, superToken)).body.shop.id;
      const shop = await makeShop('Test shop A');
      const otherShop = await makeShop('Test shop B');
      const licensesPath = `/v1/admin/shops/${shop}/licenses`;
      const otherLicensesPath = `/v1/admin/shops/${otherShop}/licenses`;
      const past = new Date(Date.now() - 86400000).toISOString();
      const future = new Date(Date.now() + 86400000).toISOString();
      const later = new Date(Date.now() + 14 * 86400000).toISOString();
      const issue = { licenseType: 'subscription', startsAt: past, expiresAt: future, graceDays: 7 };

      assert.equal((await request(licensesPath, 'POST', issue)).status, 401);
      assert.equal((await request(licensesPath, 'POST', issue, supportToken)).status, 403);
      assert.equal((await request(licensesPath, 'POST', { ...issue, expiresAt: past }, superToken)).status, 400);
      const issued = await request(licensesPath, 'POST', issue, superToken);
      assert.equal(issued.status, 201);
      assert.match(issued.body.licenseKey, /^TB-(?:[A-F0-9]{8}-){3}[A-F0-9]{8}$/);
      assert.equal(issued.body.license.graceDays, 7);
      assert.equal((await request(licensesPath, 'POST', issue, superToken)).body.error, 'active_license_exists');
      const licenseId = issued.body.license.id;
      const key = issued.body.licenseKey;
      const activation = { licenseKey: key, phone: '9876543210', deviceId: 'device-one-123',
        platform: 'android', deviceLabel: 'Owner phone', appVersion: '1.0' };
      const activate = (body) => request('/v1/licenses/activate', 'POST', body);
      const check = (body) => request('/v1/licenses/check', 'POST', body);
      const wrongKey = `${key.slice(0, -1)}${key.endsWith('A') ? 'B' : 'A'}`;
      assert.equal((await activate({ ...activation, licenseKey: wrongKey })).body.valid, false);
      assert.equal((await activate({ ...activation, phone: '1234567890' })).body.reason, 'phone_mismatch');
      assert.equal((await check(activation)).body.reason, 'device_not_bound');
      const firstActivation = await activate(activation);
      assert.equal(firstActivation.body.valid, true);
      assert.equal(firstActivation.body.deviceBound, true);
      assert.equal(firstActivation.body.graceDays, 7);
      assert.equal((await activate(activation)).body.valid, true);
      assert.equal((await check(activation)).body.valid, true);
      assert.equal((await check({ ...activation, platform: 'web' })).body.reason, 'device_mismatch');
      assert.equal((await activate({ ...activation, deviceId: 'device-two-123' })).body.reason, 'device_bound');
      const listed = await request(licensesPath, 'GET', undefined, supportToken);
      assert.equal(listed.body.licenses.length, 1);
      assert.equal(listed.body.licenses[0].devices.filter((device) => !device.unboundAt).length, 1);
      const deviceId = listed.body.licenses[0].devices[0].id;
      assert.equal((await request(`${licensesPath}/${licenseId}/devices/${deviceId}/unbind`, 'POST', undefined, supportToken)).status, 403);
      assert.equal((await request(`${licensesPath}/${licenseId}/devices/${deviceId}/unbind`, 'POST', undefined, superToken)).status, 204);
      assert.equal((await check(activation)).body.reason, 'device_not_bound');
      const iosActivation = { ...activation, deviceId: 'device-two-123',
        platform: 'ios', deviceLabel: 'Owner iPhone' };
      assert.equal((await activate(iosActivation)).body.valid, true);
      assert.equal((await check(iosActivation)).body.valid, true);
      assert.equal((await check({ ...iosActivation, platform: 'android' })).body.reason,
        'device_mismatch');
      const regenerated = await request(`${licensesPath}/${licenseId}/regenerate`, 'POST', undefined, superToken);
      assert.equal(regenerated.status, 200);
      assert.notEqual(regenerated.body.licenseKey, key);
      assert.equal((await activate(activation)).body.reason, 'invalid_key');
      const newActivation = { ...activation, licenseKey: regenerated.body.licenseKey, deviceId: 'device-three-123' };
      assert.equal((await activate(newActivation)).body.valid, true);

      assert.equal((await request(`${otherLicensesPath}/${licenseId}`, 'PATCH',
        { expiresAt: later, graceDays: 5 }, superToken)).status, 404);
      const renewed = await request(`${licensesPath}/${licenseId}`, 'PATCH',
        { expiresAt: later, graceDays: 5 }, superToken);
      assert.equal(renewed.status, 200);
      assert.equal(renewed.body.license.graceDays, 5);
      assert.equal((await request(`${licensesPath}/${licenseId}/revoke`, 'POST', undefined, superToken)).status, 204);
      assert.equal((await activate(newActivation)).body.reason, 'revoked');
      assert.equal((await request(`${licensesPath}/${licenseId}`, 'PATCH',
        { expiresAt: later, graceDays: 5 }, superToken)).body.error, 'license_revoked');

      const expired = await request(licensesPath, 'POST', {
        licenseType: 'subscription', startsAt: new Date(Date.now() - 3 * 86400000).toISOString(),
        expiresAt: past, graceDays: 0,
      }, superToken);
      assert.equal(expired.status, 201);
      const expiredCheck = await activate({ ...activation, licenseKey: expired.body.licenseKey });
      assert.equal(expiredCheck.body.reason, 'expired');
      assert.equal(expiredCheck.body.graceDays, 0);
      assert.equal(expiredCheck.body.deviceBound, false);
      assert.equal((await request(`${licensesPath}/${expired.body.license.id}`, 'PATCH',
        { expiresAt: later, graceDays: 2 }, superToken)).status, 200);
      assert.equal((await activate({ ...activation, licenseKey: expired.body.licenseKey })).body.valid, true);
      assert.equal((await request(`${licensesPath}/${expired.body.license.id}/revoke`, 'POST', undefined, superToken)).status, 204);
      const lifetime = await request(licensesPath, 'POST', {
        licenseType: 'lifetime', startsAt: past, expiresAt: null, graceDays: 30,
      }, superToken);
      assert.equal(lifetime.status, 201);
      assert.equal((await activate({ ...activation, licenseKey: lifetime.body.licenseKey })).body.valid, true);
      assert.equal((await request(`${licensesPath}/${lifetime.body.license.id}/revoke`, 'POST', undefined, superToken)).status, 204);
      const notStarted = await request(licensesPath, 'POST', {
        licenseType: 'subscription', startsAt: future, expiresAt: later, graceDays: 7,
      }, superToken);
      assert.equal(notStarted.status, 201);
      assert.equal((await activate({ ...activation, licenseKey: notStarted.body.licenseKey })).body.reason, 'not_started');

      const paymentsPath = `/v1/admin/shops/${shop}/payments`;
      const payment = (entryType, amountRupees, mode = null) => ({ entryType, amountRupees,
        mode, reference: null, note: null, occurredAt: past });
      assert.equal((await request(paymentsPath, 'POST', payment('charge', 1000), supportToken)).status, 403);
      assert.equal((await request(paymentsPath, 'POST', payment('receipt', 400), superToken)).status, 400);
      assert.equal((await request(paymentsPath, 'POST', payment('charge', 1000), superToken)).status, 201);
      assert.equal((await request(paymentsPath, 'POST', payment('receipt', 400, 'upi'), superToken)).status, 201);
      assert.equal((await request(paymentsPath, 'POST', payment('refund', 401, 'upi'), superToken)).body.error, 'refund_exceeds_receipts');
      assert.equal((await request(paymentsPath, 'POST', payment('refund', 100, 'upi'), superToken)).status, 201);
      const ledger = await request(paymentsPath, 'GET', undefined, supportToken);
      assert.equal(ledger.status, 200);
      assert.equal(ledger.body.balance.balanceRupees, '700');
      assert.equal(ledger.body.payments.length, 3);
      assert.equal(ledger.body.total, 3);
      for (let index = 0; index < 25; index++) {
        assert.equal((await request(paymentsPath, 'POST', payment('charge', 1), superToken)).status, 201);
      }
      assert.equal((await request(paymentsPath, 'GET', undefined, supportToken)).body.payments.length, 25);
      const secondPage = await request(`${paymentsPath}?page=2`, 'GET', undefined, supportToken);
      assert.equal(secondPage.body.payments.length, 3);
      assert.equal(secondPage.body.balance.balanceRupees, '725');
      assert.equal((await request(`/v1/admin/shops/${otherShop}/payments`, 'GET', undefined, supportToken)).body.payments.length, 0);
      const audit = await pool.query(`SELECT action FROM admin_audit_logs WHERE shop_id = $1 AND
        (action LIKE 'license.%' OR action LIKE 'device.%' OR action = 'payment.record')`, [shop]);
      assert.ok(audit.rowCount >= 10);
    } finally {
      if (server) await new Promise((resolve) => server.close(resolve));
      await pool.end();
    }
  });

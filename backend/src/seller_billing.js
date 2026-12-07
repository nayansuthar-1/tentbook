import express from 'express';
import { createHash, randomBytes } from 'node:crypto';
import { z } from 'zod';
import { publicProfile } from './app_profile.js';

const id = z.uuid();
const instant = z.iso.datetime({ offset: true });
const licenseInput = z.object({
  licenseType: z.enum(['lifetime', 'subscription']),
  startsAt: instant,
  expiresAt: instant.nullable(),
  graceDays: z.number().int().min(0).max(365),
}).strict().refine((value) => value.expiresAt === null || Date.parse(value.expiresAt) > Date.parse(value.startsAt), {
  path: ['expiresAt'], message: 'Expiry must follow start',
});
const renewalInput = z.object({ expiresAt: instant.nullable(), graceDays: z.number().int().min(0).max(365) }).strict();
const paymentInput = z.object({
  entryType: z.enum(['charge', 'receipt', 'refund']),
  amountRupees: z.number().int().min(1).max(1000000000),
  mode: z.enum(['cash', 'upi', 'bank']).nullable(),
  reference: z.string().trim().max(160).nullable(),
  note: z.string().trim().max(1000).nullable(),
  occurredAt: instant,
}).strict().refine((value) => value.entryType === 'charge' || value.mode !== null, {
  path: ['mode'], message: 'Receipt and refund require a payment mode',
});
const paymentListInput = z.object({ page: z.coerce.number().int().min(1).max(100000).default(1) }).strict();
const activationInput = z.object({
  licenseKey: z.string().regex(/^TB-[A-F0-9]{8}-[A-F0-9]{8}-[A-F0-9]{8}-[A-F0-9]{8}$/),
  phone: z.string().min(7).max(20),
  deviceId: z.string().min(8).max(256),
  platform: z.enum(['android', 'web', 'ios']),
  deviceLabel: z.string().trim().max(120).optional(),
  appVersion: z.string().trim().regex(/^\d{1,5}\.\d{1,5}(?:\.\d{1,5})?(?:\+\d{1,8})?$/).optional(),
}).strict();
const digest = (value) => createHash('sha256').update(value).digest('hex');
const olderThan = (version, minimum) => {
  if (!version) return true;
  const a = version.split('+')[0].split('.').map(Number);
  const b = minimum.split('.').map(Number);
  for (let index = 0; index < 3; index++) {
    const part = a[index] ?? 0;
    if (part !== b[index]) return part < b[index];
  }
  return false;
};
const digits = (value) => value.replace(/\D/g, '');
const newKey = () => `TB-${randomBytes(16).toString('hex').toUpperCase().match(/.{8}/g).join('-')}`;

export class BillingError extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}
const fail = (status, code) => { throw new BillingError(status, code); };
const onlySeller = (req) => {
  if (req.admin.role !== 'super_admin' && req.admin.role !== 'support_sales') fail(403, 'forbidden');
};
const onlySuper = (req) => {
  if (req.admin.role !== 'super_admin') fail(403, 'forbidden');
};
async function transaction(pool, action) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await action(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally { client.release(); }
}
async function lockShop(client, shopId) {
  const shop = await client.query('SELECT id, phone FROM shops WHERE id = $1 AND deleted_at IS NULL FOR UPDATE', [shopId]);
  if (!shop.rowCount) fail(404, 'shop_not_found');
  return shop.rows[0];
}
async function audit(client, adminId, shopId, action, type, targetId, details = {}) {
  await client.query(`INSERT INTO admin_audit_logs (admin_user_id, shop_id, action, target_type, target_id, details)
    VALUES ($1, $2, $3, $4, $5, $6)`, [adminId, shopId, action, type, targetId, JSON.stringify(details)]);
}
const licenseColumns = `l.id, l.shop_id, l.license_type, l.status, l.starts_at, l.expires_at,
  l.grace_days, l.created_at, l.updated_at`;
const publicLicense = (row) => ({
  id: row.id, shopId: row.shop_id, licenseType: row.license_type, status: row.status,
  startsAt: row.starts_at, expiresAt: row.expires_at, graceDays: row.grace_days,
  createdAt: row.created_at, updatedAt: row.updated_at,
});
const publicDevice = (row) => ({
  id: row.id, deviceLabel: row.device_label, platform: row.platform,
  appVersion: row.app_version, boundAt: row.bound_at, lastCheckAt: row.last_check_at,
  unboundAt: row.unbound_at,
});
const publicPayment = (row) => ({
  id: row.id, entryType: row.entry_type, amountRupees: Number(row.amount_rupees),
  mode: row.mode, reference: row.reference, note: row.note, occurredAt: row.occurred_at,
  recordedBy: row.recorded_by, createdAt: row.created_at,
});
async function balance(client, shopId) {
  const result = await client.query(`SELECT
    coalesce(sum(CASE WHEN entry_type = 'charge' THEN amount_rupees ELSE 0 END), 0)::text AS charges,
    coalesce(sum(CASE WHEN entry_type = 'receipt' THEN amount_rupees ELSE 0 END), 0)::text AS receipts,
    coalesce(sum(CASE WHEN entry_type = 'refund' THEN amount_rupees ELSE 0 END), 0)::text AS refunds
    FROM admin_payments WHERE shop_id = $1 AND deleted_at IS NULL`, [shopId]);
  const { charges, receipts, refunds } = result.rows[0];
  return {
    chargesRupees: charges, receiptsRupees: receipts, refundsRupees: refunds,
    balanceRupees: (BigInt(charges) - BigInt(receipts) + BigInt(refunds)).toString(),
  };
}

export function sellerBillingRouter(pool, requireAdmin, authLimit) {
  const router = express.Router();
  router.get('/v1/admin/shops/:id/licenses', requireAdmin, async (req, res) => {
    onlySeller(req);
    const shopId = id.parse(req.params.id);
    const exists = await pool.query('SELECT 1 FROM shops WHERE id = $1 AND deleted_at IS NULL', [shopId]);
    if (!exists.rowCount) fail(404, 'shop_not_found');
    const [licenses, devices] = await Promise.all([
      pool.query(`SELECT ${licenseColumns} FROM licenses l WHERE l.shop_id = $1 AND l.deleted_at IS NULL ORDER BY l.created_at DESC, l.id DESC`, [shopId]),
      pool.query(`SELECT d.id, d.license_id, d.device_label, d.platform, d.app_version,
        d.bound_at, d.last_check_at, d.unbound_at FROM devices d WHERE d.shop_id = $1 AND d.deleted_at IS NULL
        ORDER BY d.bound_at DESC, d.id DESC`, [shopId]),
    ]);
    res.json({ licenses: licenses.rows.map((row) => ({ ...publicLicense(row),
      devices: devices.rows.filter((device) => device.license_id === row.id).map(publicDevice),
    })) });
  });

  router.post('/v1/admin/shops/:id/licenses', requireAdmin, async (req, res) => {
    onlySuper(req);
    const shopId = id.parse(req.params.id);
    const input = licenseInput.parse(req.body);
    const result = await transaction(pool, async (client) => {
      await lockShop(client, shopId);
      const current = await client.query("SELECT 1 FROM licenses WHERE shop_id = $1 AND status = 'active' AND deleted_at IS NULL", [shopId]);
      if (current.rowCount) fail(409, 'active_license_exists');
      const key = newKey();
      const created = await client.query(`INSERT INTO licenses
        (shop_id, key_hash, license_type, starts_at, expires_at, grace_days)
        VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
      [shopId, digest(key), input.licenseType, input.startsAt, input.expiresAt, input.graceDays]);
      await audit(client, req.admin.id, shopId, 'license.issue', 'license', created.rows[0].id, {
        licenseType: input.licenseType, startsAt: input.startsAt, expiresAt: input.expiresAt, graceDays: input.graceDays,
      });
      const row = await client.query(`SELECT ${licenseColumns} FROM licenses l WHERE l.id = $1`, [created.rows[0].id]);
      return { license: publicLicense(row.rows[0]), licenseKey: key };
    });
    res.status(201).json(result);
  });

  router.patch('/v1/admin/shops/:id/licenses/:licenseId', requireAdmin, async (req, res) => {
    onlySuper(req);
    const shopId = id.parse(req.params.id);
    const licenseId = id.parse(req.params.licenseId);
    const input = renewalInput.parse(req.body);
    const license = await transaction(pool, async (client) => {
      await lockShop(client, shopId);
      const prior = await client.query(`SELECT starts_at, status FROM licenses WHERE id = $1 AND shop_id = $2 AND deleted_at IS NULL FOR UPDATE`, [licenseId, shopId]);
      if (!prior.rowCount) fail(404, 'license_not_found');
      if (prior.rows[0].status === 'revoked') fail(409, 'license_revoked');
      if (input.expiresAt && Date.parse(input.expiresAt) <= prior.rows[0].starts_at.getTime()) fail(400, 'expiry_before_start');
      const updated = await client.query(`UPDATE licenses SET expires_at = $1, grace_days = $2, updated_at = now()
        WHERE id = $3 RETURNING id`, [input.expiresAt, input.graceDays, licenseId]);
      await audit(client, req.admin.id, shopId, 'license.renew', 'license', licenseId, input);
      const row = await client.query(`SELECT ${licenseColumns} FROM licenses l WHERE l.id = $1`, [updated.rows[0].id]);
      return publicLicense(row.rows[0]);
    });
    res.json({ license });
  });

  router.post('/v1/admin/shops/:id/licenses/:licenseId/revoke', requireAdmin, async (req, res) => {
    onlySuper(req);
    const shopId = id.parse(req.params.id);
    const licenseId = id.parse(req.params.licenseId);
    await transaction(pool, async (client) => {
      await lockShop(client, shopId);
      const changed = await client.query(`UPDATE licenses SET status = 'revoked', updated_at = now()
        WHERE id = $1 AND shop_id = $2 AND status = 'active' AND deleted_at IS NULL RETURNING id`, [licenseId, shopId]);
      if (!changed.rowCount) fail(409, 'license_not_active');
      await audit(client, req.admin.id, shopId, 'license.revoke', 'license', licenseId);
    });
    res.status(204).end();
  });

  router.post('/v1/admin/shops/:id/licenses/:licenseId/regenerate', requireAdmin, async (req, res) => {
    onlySuper(req);
    const shopId = id.parse(req.params.id);
    const licenseId = id.parse(req.params.licenseId);
    const key = await transaction(pool, async (client) => {
      await lockShop(client, shopId);
      const next = newKey();
      const changed = await client.query(`UPDATE licenses SET key_hash = $1, updated_at = now()
        WHERE id = $2 AND shop_id = $3 AND status = 'active' AND deleted_at IS NULL RETURNING id`, [digest(next), licenseId, shopId]);
      if (!changed.rowCount) fail(409, 'license_not_active');
      await client.query(`UPDATE devices SET unbound_at = now(), updated_at = now()
        WHERE license_id = $1 AND unbound_at IS NULL AND deleted_at IS NULL`, [licenseId]);
      await audit(client, req.admin.id, shopId, 'license.regenerate', 'license', licenseId);
      return next;
    });
    res.json({ licenseKey: key });
  });

  router.post('/v1/admin/shops/:id/licenses/:licenseId/devices/:deviceId/unbind', requireAdmin, async (req, res) => {
    onlySuper(req);
    const shopId = id.parse(req.params.id);
    const licenseId = id.parse(req.params.licenseId);
    const deviceId = id.parse(req.params.deviceId);
    await transaction(pool, async (client) => {
      await lockShop(client, shopId);
      const changed = await client.query(`UPDATE devices SET unbound_at = now(), updated_at = now()
        WHERE id = $1 AND license_id = $2 AND shop_id = $3 AND unbound_at IS NULL AND deleted_at IS NULL RETURNING id`,
      [deviceId, licenseId, shopId]);
      if (!changed.rowCount) fail(409, 'device_not_bound');
      await audit(client, req.admin.id, shopId, 'device.unbind', 'device', deviceId, { licenseId });
    });
    res.status(204).end();
  });

  router.get('/v1/admin/shops/:id/payments', requireAdmin, async (req, res) => {
    onlySeller(req);
    const shopId = id.parse(req.params.id);
    const { page } = paymentListInput.parse(req.query);
    const exists = await pool.query('SELECT 1 FROM shops WHERE id = $1 AND deleted_at IS NULL', [shopId]);
    if (!exists.rowCount) fail(404, 'shop_not_found');
    const [payments, totals, count] = await Promise.all([
      pool.query(`SELECT p.id, p.entry_type, p.amount_rupees, p.mode, p.reference, p.note,
        p.occurred_at, p.created_at, a.email AS recorded_by FROM admin_payments p
        JOIN admin_users a ON a.id = p.recorded_by_admin_id
        WHERE p.shop_id = $1 AND p.deleted_at IS NULL ORDER BY p.occurred_at DESC, p.id DESC LIMIT 25 OFFSET $2`,
      [shopId, (page - 1) * 25]),
      balance(pool, shopId),
      pool.query('SELECT count(*)::integer AS total FROM admin_payments WHERE shop_id = $1 AND deleted_at IS NULL', [shopId]),
    ]);
    res.json({ payments: payments.rows.map(publicPayment), balance: totals, total: count.rows[0].total, page });
  });

  router.post('/v1/admin/shops/:id/payments', requireAdmin, async (req, res) => {
    onlySuper(req);
    const shopId = id.parse(req.params.id);
    const input = paymentInput.parse(req.body);
    const result = await transaction(pool, async (client) => {
      await lockShop(client, shopId);
      if (input.entryType === 'refund') {
        const totals = await balance(client, shopId);
        if (BigInt(input.amountRupees) > BigInt(totals.receiptsRupees) - BigInt(totals.refundsRupees)) fail(409, 'refund_exceeds_receipts');
      }
      const inserted = await client.query(`INSERT INTO admin_payments
        (shop_id, entry_type, amount_rupees, mode, reference, note, occurred_at, recorded_by_admin_id)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        RETURNING id`, [shopId, input.entryType, input.amountRupees, input.mode,
        input.reference || null, input.note || null, input.occurredAt, req.admin.id]);
      await audit(client, req.admin.id, shopId, 'payment.record', 'admin_payment', inserted.rows[0].id, {
        entryType: input.entryType, amountRupees: input.amountRupees,
      });
      const payment = await client.query(`SELECT p.id, p.entry_type, p.amount_rupees, p.mode, p.reference, p.note,
        p.occurred_at, p.created_at, a.email AS recorded_by FROM admin_payments p
        JOIN admin_users a ON a.id = p.recorded_by_admin_id WHERE p.id = $1`, [inserted.rows[0].id]);
      return { payment: publicPayment(payment.rows[0]), balance: await balance(client, shopId) };
    });
    res.status(201).json(result);
  });

  // The app presents the key and owner phone. The key is never stored in plaintext.
  async function verifyDevice(req, res, bind) {
    const input = activationInput.parse(req.body);
    const result = await transaction(pool, async (client) => {
      const found = await client.query(`SELECT l.id, l.shop_id, l.license_type, l.status, l.starts_at,
        l.expires_at, l.grace_days, s.id AS profile_id, s.shop_name, s.owner_name,
        s.phone, s.address, s.gstin, s.upi_id, s.logo_path, s.invoice_footer,
        s.invoice_terms, s.created_at AS profile_created_at, s.updated_at AS profile_updated_at
        FROM licenses l JOIN shops s ON s.id = l.shop_id
        WHERE l.key_hash = $1 AND l.deleted_at IS NULL AND s.deleted_at IS NULL FOR UPDATE OF l`, [digest(input.licenseKey)]);
      if (!found.rowCount) return { valid: false, reason: 'invalid_key' };
      const license = found.rows[0];
      if (digits(license.phone) !== digits(input.phone)) return { valid: false, reason: 'phone_mismatch' };
      const details = { shopId: license.shop_id, licenseType: license.license_type,
        startsAt: license.starts_at, expiresAt: license.expires_at,
        graceDays: license.grace_days, checkedAt: new Date() };
      if (license.status !== 'active') return { ...details, valid: false, reason: 'revoked', deviceBound: false };
      const now = Date.now();
      if (license.starts_at.getTime() > now) return { ...details, valid: false, reason: 'not_started', deviceBound: false };
      if (license.expires_at && license.expires_at.getTime() <= now) return { ...details, valid: false, reason: 'expired', deviceBound: false };
      const versionRule = await client.query(`SELECT minimum_version, force_update_message
        FROM app_versions WHERE platform = $1 AND deleted_at IS NULL`, [input.platform]);
      if (versionRule.rowCount && olderThan(input.appVersion, versionRule.rows[0].minimum_version)) {
        return { ...details, valid: false, reason: 'update_required', deviceBound: false,
          minimumVersion: versionRule.rows[0].minimum_version,
          forceUpdateMessage: versionRule.rows[0].force_update_message };
      }
      const deviceHash = digest(input.deviceId);
      const existing = await client.query(`SELECT id, device_id_hash, platform FROM devices
        WHERE license_id = $1 AND unbound_at IS NULL AND deleted_at IS NULL FOR UPDATE`, [license.id]);
      if (existing.rows.some((row) => row.device_id_hash !== deviceHash)) return { ...details, valid: false, reason: 'device_bound', deviceBound: false };
      const bound = existing.rows.find((row) => row.device_id_hash === deviceHash);
      if (bound && bound.platform !== input.platform) return { ...details, valid: false, reason: 'device_mismatch', deviceBound: false };
      if (!bound && !bind) return { ...details, valid: false, reason: 'device_not_bound', deviceBound: false };
      if (bound) {
        await client.query(`UPDATE devices SET last_check_at = now(), app_version = coalesce($1, app_version), updated_at = now()
          WHERE id = $2`, [input.appVersion || null, bound.id]);
      } else {
        await client.query(`INSERT INTO devices (shop_id, license_id, device_id_hash, device_label, platform,
          app_version, last_check_at) VALUES ($1, $2, $3, $4, $5, $6, now())`,
        [license.shop_id, license.id, deviceHash, input.deviceLabel || null, input.platform, input.appVersion || null]);
      }
      return { ...details, valid: true, deviceBound: true,
        profile: publicProfile({ ...license, id: license.profile_id,
          created_at: license.profile_created_at, updated_at: license.profile_updated_at }) };
    });
    res.json(result);
  }
  router.post('/v1/licenses/activate', authLimit, (req, res) => verifyDevice(req, res, true));
  router.post('/v1/licenses/check', authLimit, (req, res) => verifyDevice(req, res, false));
  return router;
}

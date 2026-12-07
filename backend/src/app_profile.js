import express from 'express';
import { createHash } from 'node:crypto';
import { z } from 'zod';
import { withShop } from './db.js';

const keyPattern = /^TB-[A-F0-9]{8}-[A-F0-9]{8}-[A-F0-9]{8}-[A-F0-9]{8}$/;
const phone = z.string().trim().regex(/^\+?[0-9 -]{7,20}$/).refine((value) => {
  const length = value.replace(/\D/g, '').length;
  return length >= 7 && length <= 15;
});
const profileInput = z.object({
  shopName: z.string().trim().min(1).max(160),
  ownerName: z.string().trim().min(1).max(160),
  phone,
  address: z.string().trim().max(500).nullable(),
  gstin: z.string().trim().max(15).nullable(),
  upiId: z.string().trim().max(120).nullable(),
  invoiceFooter: z.string().trim().max(500).nullable(),
  invoiceTerms: z.string().trim().max(1000).nullable(),
}).strict();
const logoInput = z.object({ logoData: z.string().max(700000).nullable() }).strict();
function validLogo(value) {
  if (value === null) return true;
  const match = /^data:image\/(jpeg|png|webp);base64,([A-Za-z0-9+/]+={0,2})$/.exec(value);
  if (!match) return false;
  const bytes = Buffer.from(match[2], 'base64');
  if (!bytes.length || bytes.length > 512 * 1024) return false;
  if (match[1] === 'jpeg') return bytes.length >= 4 && bytes[0] === 0xff &&
    bytes[1] === 0xd8 && bytes[bytes.length - 2] === 0xff && bytes[bytes.length - 1] === 0xd9;
  if (match[1] === 'png') return bytes.length >= 24 &&
    bytes.subarray(0, 8).equals(Buffer.from('89504e470d0a1a0a', 'hex')) &&
    bytes.subarray(12, 16).toString('ascii') === 'IHDR';
  return bytes.length >= 16 && bytes.subarray(0, 4).toString('ascii') === 'RIFF' &&
    bytes.subarray(8, 12).toString('ascii') === 'WEBP';
}
const digest = (value) => createHash('sha256').update(value).digest('hex');
const columns = `id, shop_name, owner_name, phone, address, gstin, upi_id,
  logo_path, invoice_footer, invoice_terms, created_at, updated_at`;
export const publicProfile = (row) => ({
  id: row.id, shopName: row.shop_name, ownerName: row.owner_name,
  phone: row.phone, address: row.address, gstin: row.gstin,
  upiId: row.upi_id, logoPath: row.logo_path,
  invoiceFooter: row.invoice_footer, invoiceTerms: row.invoice_terms,
  createdAt: row.created_at, updatedAt: row.updated_at,
});

export function requireAppDevice(pool) {
  return async function (req, res, next) {
    try {
      const match = /^License (TB-[A-F0-9-]+)$/.exec(req.get('authorization') ?? '');
      const deviceId = req.get('x-device-id') ?? '';
      if (!match || !keyPattern.test(match[1]) || deviceId.length < 8 || deviceId.length > 256) {
        return res.status(401).json({ error: 'unauthorized' });
      }
      const result = await pool.query(`SELECT l.shop_id FROM licenses l
        JOIN devices d ON d.license_id = l.id AND d.shop_id = l.shop_id
        JOIN shops s ON s.id = l.shop_id
        WHERE l.key_hash = $1 AND d.device_id_hash = $2
          AND l.status = 'active' AND l.starts_at <= now()
          AND (l.expires_at IS NULL OR l.expires_at > now())
          AND l.deleted_at IS NULL AND d.deleted_at IS NULL AND d.unbound_at IS NULL
          AND s.deleted_at IS NULL`, [digest(match[1]), digest(deviceId)]);
      if (!result.rowCount) return res.status(403).json({ error: 'license_inactive' });
      req.shopId = result.rows[0].shop_id;
      req.deviceHash = digest(deviceId);
      next();
    } catch (error) { next(error); }
  };
}

export function appProfileRouter(pool, authLimit, staffAuth) {
  const router = express.Router();
  const requireDevice = requireAppDevice(pool);

  router.get('/v1/app/profile', authLimit, requireDevice, staffAuth, async (req, res) => {
    if (req.staff.role !== 'owner') return res.status(403).json({ error: 'forbidden' });
    const result = await withShop(pool, req.shopId, (client) =>
      client.query(`SELECT ${columns} FROM shops WHERE id = $1 AND deleted_at IS NULL`, [req.shopId]));
    if (!result.rowCount) return res.status(404).json({ error: 'not_found' });
    res.json({ profile: publicProfile(result.rows[0]) });
  });

  router.patch('/v1/app/profile', authLimit, requireDevice, staffAuth, async (req, res) => {
    if (req.staff.role !== 'owner') return res.status(403).json({ error: 'forbidden' });
    const input = profileInput.parse(req.body);
    const profile = await withShop(pool, req.shopId, async (client) => {
      const result = await client.query(`UPDATE shops SET shop_name = $1, owner_name = $2,
        phone = $3, address = $4, gstin = $5, upi_id = $6, invoice_footer = $7,
        invoice_terms = $8, updated_at = now() WHERE id = $9 AND deleted_at IS NULL
        RETURNING ${columns}`,
      [input.shopName, input.ownerName, input.phone, input.address,
        input.gstin, input.upiId, input.invoiceFooter, input.invoiceTerms, req.shopId]);
      if (!result.rowCount) return null;
      await client.query(`INSERT INTO activity_logs
        (shop_id, staff_id, action, target_type, target_id, details)
        VALUES ($1, $2, 'profile.update', 'shop', $1, $3)`,
      [req.shopId, req.staff.id, JSON.stringify({ fields: Object.keys(input) })]);
      return publicProfile(result.rows[0]);
    });
    if (!profile) return res.status(404).json({ error: 'not_found' });
    res.json({ profile });
  });
  router.patch('/v1/app/profile/logo', authLimit, requireDevice, staffAuth, async (req, res) => {
    if (req.staff.role !== 'owner') return res.status(403).json({ error: 'forbidden' });
    const input = logoInput.parse(req.body);
    if (!validLogo(input.logoData)) return res.status(400).json({ error: 'invalid_logo' });
    const result = await withShop(pool, req.shopId, async (client) => {
      const updated = await client.query(`UPDATE shops SET logo_path = $1,
        updated_at = now() WHERE id = $2 AND deleted_at IS NULL
        RETURNING ${columns}`, [input.logoData, req.shopId]);
      if (updated.rowCount) await client.query(`INSERT INTO activity_logs
        (shop_id, staff_id, action, target_type, target_id)
        VALUES ($1,$2,'profile.logo.update','shop',$1)`,
      [req.shopId, req.staff.id]);
      return updated;
    });
    if (!result.rowCount) return res.status(404).json({ error: 'not_found' });
    res.json({ profile: publicProfile(result.rows[0]) });
  });
  return router;
}

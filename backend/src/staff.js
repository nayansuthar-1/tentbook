import express from 'express';
import jwt from 'jsonwebtoken';
import { createHash } from 'node:crypto';
import { z } from 'zod';
import { withShop } from './db.js';
import { requireAppDevice } from './app_profile.js';
import { hashPassword, verifyPassword } from './password.js';

const pinInput = z.string().regex(/^[0-9]{6,12}$/);
const personInput = z.object({
  name: z.string().trim().min(1).max(160),
  phone: z.string().trim().max(20).nullable(),
  role: z.enum(['manager', 'staff']),
  pin: pinInput,
}).strict();
const updateInput = z.object({
  name: z.string().trim().min(1).max(160).optional(),
  phone: z.string().trim().max(20).nullable().optional(),
  role: z.enum(['manager', 'staff']).optional(),
  pin: pinInput.optional(),
  isActive: z.boolean().optional(),
}).strict().refine((value) => Object.keys(value).length > 0);
const loginInput = z.object({ staffId: z.uuid(), pin: pinInput }).strict();
const pinChangeInput = z.object({ currentPin: pinInput, newPin: pinInput }).strict()
  .refine((value) => value.currentPin !== value.newPin);
const idInput = z.uuid();
const deviceHash = (req) => createHash('sha256')
  .update(req.get('x-device-id') ?? '').digest('hex');

const publicStaff = (row) => ({
  id: row.id, name: row.name, phone: row.phone, role: row.role,
  isActive: row.is_active, credentialVersion: row.credential_version,
  createdAt: row.created_at,
  updatedAt: row.updated_at,
});

async function log(client, shopId, staffId, action, type, id, details = {}) {
  await client.query(`INSERT INTO activity_logs
    (shop_id, staff_id, action, target_type, target_id, details)
    VALUES ($1,$2,$3,$4,$5,$6)`,
  [shopId, staffId, action, type, id, JSON.stringify(details)]);
}

export function requireStaff(pool, secret) {
  return async (req, res, next) => {
    try {
      const count = await withShop(pool, req.shopId, (client) => client.query(
        `SELECT 1 FROM staff WHERE shop_id=$1
         AND deleted_at IS NULL LIMIT 1`, [req.shopId]));
      if (!count.rowCount) {
        req.staff = { id: null, name: null, role: 'owner', legacy: true };
        return next();
      }
      const token = req.get('x-staff-token') ?? '';
      let claims;
      try {
        claims = jwt.verify(token, secret, {
          issuer: 'tentbook-api', audience: 'tentbook-staff', algorithms: ['HS256'],
        });
      } catch (_) { return res.status(401).json({ error: 'staff_login_required' }); }
      if (claims.scope !== 'staff' || claims.shopId !== req.shopId ||
          claims.deviceHash !== deviceHash(req) ||
          !z.uuid().safeParse(claims.sub).success) {
        return res.status(401).json({ error: 'staff_login_required' });
      }
      const result = await withShop(pool, req.shopId, (client) => client.query(
        `SELECT id,name,role,credential_version FROM staff
         WHERE shop_id=$1 AND id=$2 AND is_active=true AND deleted_at IS NULL`,
        [req.shopId, claims.sub]));
      const staff = result.rows[0];
      if (!staff || staff.credential_version !== claims.version) {
        return res.status(403).json({ error: 'staff_inactive' });
      }
      req.staff = staff;
      next();
    } catch (error) { next(error); }
  };
}

export function staffRouter(pool, secret, authLimit, appLimit) {
  const router = express.Router();
  const device = requireAppDevice(pool);
  const staffAuth = requireStaff(pool, secret);
  const manage = (req, res, next) => !req.staff.legacy &&
    ['owner', 'manager'].includes(req.staff.role)
    ? next() : res.status(403).json({ error: 'forbidden' });
  const owner = (req, res, next) => req.staff.role === 'owner'
    ? next() : res.status(403).json({ error: 'forbidden' });

  router.get('/v1/app/staff', appLimit, device, async (req, res) => {
    const result = await withShop(pool, req.shopId, (client) => client.query(
      `SELECT id,name,phone,role,is_active,credential_version,
        created_at,updated_at FROM staff
       WHERE shop_id=$1 AND deleted_at IS NULL ORDER BY created_at,id`, [req.shopId]));
    res.json({ staff: result.rows.map(publicStaff) });
  });

  router.post('/v1/app/staff/bootstrap', authLimit, device, async (req, res) => {
    const pin = pinInput.parse(req.body?.pin);
    const hash = await hashPassword(pin);
    const result = await withShop(pool, req.shopId, async (client) => {
      await client.query('SELECT pg_advisory_xact_lock(hashtext($1))', [req.shopId]);
      const exists = await client.query(`SELECT 1 FROM staff WHERE shop_id=$1
        AND role='owner' AND deleted_at IS NULL`, [req.shopId]);
      if (exists.rowCount) return null;
      const shop = await client.query('SELECT owner_name FROM shops WHERE id=$1', [req.shopId]);
      const saved = await client.query(`INSERT INTO staff
        (shop_id,name,role,pin_hash) VALUES ($1,$2,'owner',$3)
        RETURNING id,name,phone,role,is_active,created_at,updated_at,credential_version`,
      [req.shopId, shop.rows[0].owner_name, hash]);
      await log(client, req.shopId, saved.rows[0].id, 'staff.bootstrap',
        'staff', saved.rows[0].id);
      return saved.rows[0];
    });
    if (!result) return res.status(409).json({ error: 'owner_exists' });
    res.status(201).json({ staff: publicStaff(result) });
  });

  router.post('/v1/app/staff/login', authLimit, device, async (req, res) => {
    const input = loginInput.parse(req.body);
    const result = await withShop(pool, req.shopId, (client) => client.query(
      `SELECT id,name,phone,role,is_active,pin_hash,credential_version,
        created_at,updated_at FROM staff WHERE shop_id=$1 AND id=$2
        AND deleted_at IS NULL`, [req.shopId, input.staffId]));
    const row = result.rows[0];
    if (!row || !row.is_active || !(await verifyPassword(input.pin, row.pin_hash))) {
      return res.status(401).json({ error: 'invalid_pin' });
    }
    const token = jwt.sign({ scope: 'staff', shopId: req.shopId,
      deviceHash: deviceHash(req),
      version: row.credential_version }, secret, {
      subject: row.id, issuer: 'tentbook-api', audience: 'tentbook-staff',
      algorithm: 'HS256', expiresIn: '24h',
    });
    await withShop(pool, req.shopId, (client) => log(client, req.shopId,
      row.id, 'staff.login', 'staff', row.id));
    res.json({ staff: publicStaff(row), token });
  });

  router.patch('/v1/app/staff/me/pin', authLimit, device, staffAuth,
    async (req, res) => {
      if (req.staff.legacy) return res.status(409).json({ error: 'owner_setup_required' });
      const input = pinChangeInput.parse(req.body);
      const changed = await withShop(pool, req.shopId, async (client) => {
        const current = await client.query(`SELECT pin_hash FROM staff
          WHERE shop_id=$1 AND id=$2 AND is_active=true AND deleted_at IS NULL
          FOR UPDATE`,
        [req.shopId, req.staff.id]);
        if (!current.rowCount || !(await verifyPassword(input.currentPin,
            current.rows[0].pin_hash))) return false;
        await client.query(`UPDATE staff SET pin_hash=$3,
          credential_version=credential_version+1, updated_at=now()
          WHERE shop_id=$1 AND id=$2`,
        [req.shopId, req.staff.id, await hashPassword(input.newPin)]);
        await log(client, req.shopId, req.staff.id, 'staff.pin.change',
          'staff', req.staff.id);
        return true;
      });
      if (!changed) return res.status(401).json({ error: 'invalid_pin' });
      res.status(204).end();
    });

  router.get('/v1/app/staff/assigned', appLimit, device, staffAuth,
    async (req, res) => {
      if (req.staff.role !== 'staff') {
        return res.status(403).json({ error: 'forbidden' });
      }
      const bookings = await withShop(pool, req.shopId, async (client) => {
        const rows = await client.query(`SELECT b.id,b.customer_id,b.venue,
          b.event_start_date,b.event_end_date,b.status,c.name AS customer_name
          FROM booking_assignments a JOIN bookings b
            ON b.shop_id=a.shop_id AND b.id=a.booking_id
          JOIN customers c ON c.shop_id=b.shop_id AND c.id=b.customer_id
          WHERE a.shop_id=$1 AND a.staff_id=$2 AND b.deleted_at IS NULL
          ORDER BY b.event_start_date,b.id`, [req.shopId, req.staff.id]);
        const result = [];
        for (const row of rows.rows) {
          const lines = await client.query(`SELECT bi.id,bi.item_id,
            coalesce(bi.one_off_name,i.name) AS name,bi.unit,bi.quantity
            FROM booking_items bi LEFT JOIN items i
              ON i.shop_id=bi.shop_id AND i.id=bi.item_id
            WHERE bi.shop_id=$1 AND bi.booking_id=$2 AND bi.deleted_at IS NULL
            ORDER BY bi.created_at,bi.id`, [req.shopId, row.id]);
          const dispatch = await client.query(`SELECT id,staff_name,
            dispatched_at,customer_representative FROM dispatch_records
            WHERE shop_id=$1 AND booking_id=$2 AND deleted_at IS NULL LIMIT 1`,
          [req.shopId, row.id]);
          const dispatched = dispatch.rows[0];
          const counts = dispatched ? await client.query(`SELECT booking_item_id,
            quantity FROM dispatch_lines WHERE shop_id=$1 AND dispatch_record_id=$2
            AND deleted_at IS NULL`, [req.shopId, dispatched.id]) : { rows: [] };
          const returned = await client.query(`SELECT rl.booking_item_id,
            coalesce(sum(rl.returned_quantity),0)::int AS returned,
            coalesce(sum(rl.lost_quantity),0)::int AS lost
            FROM return_lines rl JOIN return_records rr
              ON rr.shop_id=rl.shop_id AND rr.id=rl.return_record_id
            WHERE rr.shop_id=$1 AND rr.booking_id=$2 AND rr.deleted_at IS NULL
              AND rl.deleted_at IS NULL GROUP BY rl.booking_item_id`,
          [req.shopId, row.id]);
          result.push({ id: row.id, venue: row.venue,
            eventStartDate: row.event_start_date, eventEndDate: row.event_end_date,
            status: row.status, customerName: row.customer_name,
            lines: lines.rows.map((line) => ({ id: line.id, itemId: line.item_id,
              name: line.name, unit: line.unit, quantity: line.quantity })),
            dispatch: dispatched ? { id: dispatched.id,
              staffName: dispatched.staff_name,
              dispatchedAt: dispatched.dispatched_at,
              customerRepresentative: dispatched.customer_representative,
              lines: counts.rows.map((line) => ({ bookingItemId: line.booking_item_id,
                quantity: line.quantity })) } : null,
            returned: returned.rows.map((line) => ({
              bookingItemId: line.booking_item_id,
              returned: line.returned, lost: line.lost,
            })) });
        }
        return result;
      });
      res.json({ bookings });
    });

  router.post('/v1/app/staff', appLimit, device, staffAuth, manage,
    async (req, res) => {
      const input = personInput.parse(req.body);
      const hash = await hashPassword(input.pin);
      const result = await withShop(pool, req.shopId, async (client) => {
        const saved = await client.query(`INSERT INTO staff
          (shop_id,name,phone,role,pin_hash) VALUES ($1,$2,$3,$4,$5)
          RETURNING id,name,phone,role,is_active,credential_version,
            created_at,updated_at`,
        [req.shopId, input.name, input.phone, input.role, hash]);
        await log(client, req.shopId, req.staff.id, 'staff.create',
          'staff', saved.rows[0].id, { role: input.role });
        return saved.rows[0];
      });
      res.status(201).json({ staff: publicStaff(result) });
    });

  router.get('/v1/app/assignments', appLimit, device, staffAuth, manage,
    async (req, res) => {
      const rows = await withShop(pool, req.shopId, (client) => client.query(
        `SELECT booking_id,staff_id FROM booking_assignments
         WHERE shop_id=$1 ORDER BY booking_id,staff_id`, [req.shopId]));
      res.json({ assignments: rows.rows.map((row) => ({
        bookingId: row.booking_id, staffId: row.staff_id,
      })) });
    });

  router.patch('/v1/app/staff/:id', appLimit, device, staffAuth, manage,
    async (req, res) => {
      const id = idInput.parse(req.params.id);
      const input = updateInput.parse(req.body);
      const hash = input.pin ? await hashPassword(input.pin) : null;
      const result = await withShop(pool, req.shopId, async (client) => {
        const saved = await client.query(`UPDATE staff SET
          name=coalesce($3,name), phone=case when $4::boolean then $5 else phone end,
          role=coalesce($6,role), is_active=coalesce($7,is_active),
          pin_hash=coalesce($8,pin_hash),
          credential_version=credential_version+case when $7=false or $8 is not null
            or $6 is not null then 1 else 0 end,
          updated_at=now() WHERE shop_id=$1 AND id=$2 AND role<>'owner'
          AND deleted_at IS NULL
          RETURNING id,name,phone,role,is_active,credential_version,
            created_at,updated_at`,
        [req.shopId, id, input.name ?? null, 'phone' in input, input.phone ?? null,
          input.role ?? null, input.isActive ?? null, hash]);
        if (!saved.rowCount) return null;
        await log(client, req.shopId, req.staff.id, 'staff.update',
          'staff', id, { fields: Object.keys(input).filter((key) => key !== 'pin') });
        return saved.rows[0];
      });
      if (!result) return res.status(404).json({ error: 'not_found' });
      res.json({ staff: publicStaff(result) });
    });

  router.put('/v1/app/bookings/:id/assignments/:staffId', appLimit,
    device, staffAuth, manage, async (req, res) => {
      const bookingId = idInput.parse(req.params.id);
      const staffId = idInput.parse(req.params.staffId);
      const applied = await withShop(pool, req.shopId, async (client) => {
        const booking = await client.query(`SELECT 1 FROM bookings WHERE
          shop_id=$1 AND id=$2 AND deleted_at IS NULL`, [req.shopId, bookingId]);
        const staff = await client.query(`SELECT 1 FROM staff WHERE shop_id=$1
          AND id=$2 AND is_active=true AND deleted_at IS NULL`, [req.shopId, staffId]);
        if (!booking.rowCount || !staff.rowCount) return false;
        await client.query(`INSERT INTO booking_assignments
          (shop_id,booking_id,staff_id,assigned_by_staff_id)
          VALUES ($1,$2,$3,$4) ON CONFLICT DO NOTHING`,
        [req.shopId, bookingId, staffId, req.staff.id]);
        await log(client, req.shopId, req.staff.id, 'booking.assign',
          'booking', bookingId, { staffId });
        return true;
      });
      if (!applied) return res.status(404).json({ error: 'not_found' });
      res.status(204).end();
    });

  router.delete('/v1/app/bookings/:id/assignments/:staffId', appLimit,
    device, staffAuth, manage, async (req, res) => {
      const bookingId = idInput.parse(req.params.id);
      const staffId = idInput.parse(req.params.staffId);
      await withShop(pool, req.shopId, async (client) => {
        await client.query(`DELETE FROM booking_assignments WHERE
          shop_id=$1 AND booking_id=$2 AND staff_id=$3`,
        [req.shopId, bookingId, staffId]);
        await log(client, req.shopId, req.staff.id, 'booking.unassign',
          'booking', bookingId, { staffId });
      });
      res.status(204).end();
    });

  router.get('/v1/app/activity', appLimit, device, staffAuth, owner,
    async (req, res) => {
      const rows = await withShop(pool, req.shopId, (client) => client.query(
        `SELECT l.id,l.staff_id,l.action,l.target_type,l.target_id,l.details,l.occurred_at,
          s.name AS staff_name FROM activity_logs l LEFT JOIN staff s
          ON s.shop_id=l.shop_id AND s.id=l.staff_id
          WHERE l.shop_id=$1 AND l.deleted_at IS NULL
          ORDER BY l.occurred_at DESC,l.id DESC LIMIT 100`, [req.shopId]));
      res.json({ activity: rows.rows.map((row) => ({
        id: row.id, staffId: row.staff_id, action: row.action,
        targetType: row.target_type,
        targetId: row.target_id, details: row.details,
        occurredAt: row.occurred_at, staffName: row.staff_name,
      })) });
    });
  return router;
}

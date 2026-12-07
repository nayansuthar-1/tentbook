import express from 'express';
import { z } from 'zod';
import { BillingError } from './seller_billing.js';
import { requireAppDevice } from './app_profile.js';

const fail = (status, code) => { throw new BillingError(status, code); };
const id = z.uuid();
const instant = z.iso.datetime({ offset: true });
const pageInput = z.object({ page: z.coerce.number().int().min(1).max(100000).default(1) }).strict();
const catalogInput = z.object({
  name: z.string().trim().min(1).max(160),
  category: z.string().trim().min(1).max(80),
  unit: z.string().trim().min(1).max(40),
  defaultRateRupees: z.number().int().safe().min(0).max(1000000000),
  defaultPricingMode: z.enum(['per_day', 'per_event']),
  imagePath: z.string().regex(/^assets\/catalog\/[a-z]+\.png$/).nullable(),
  sortOrder: z.number().int().min(0).max(1000000),
}).strict();
const catalogUpdate = catalogInput.partial().refine((value) => Object.keys(value).length > 0);
const versionInput = z.object({
  minimumVersion: z.string().regex(/^\d{1,5}\.\d{1,5}\.\d{1,5}$/),
  forceUpdateMessage: z.string().trim().min(1).max(500),
}).strict();
const announcementFields = {
  title: z.string().trim().min(1).max(160),
  body: z.string().trim().min(1).max(4000),
  startsAt: instant,
  endsAt: instant.nullable(),
  shopIds: z.array(id).max(200),
};
const announcementInput = z.object(announcementFields).strict().refine((value) => value.endsAt === null || Date.parse(value.endsAt) > Date.parse(value.startsAt), {
  path: ['endsAt'], message: 'End must follow start',
}).refine((value) => new Set(value.shopIds).size === value.shopIds.length, {
  path: ['shopIds'], message: 'Targets must be unique',
});
const announcementUpdate = z.object(announcementFields).partial().strict()
  .refine((value) => Object.keys(value).length > 0);
const ticketInput = z.object({ status: z.enum(['open', 'in_progress', 'resolved']).optional() }).strict();
const auditInput = z.object({
  page: z.coerce.number().int().min(1).max(100000).default(1),
  shopId: id.optional(),
}).strict();
const onlySuper = (req) => { if (req.admin.role !== 'super_admin') fail(403, 'forbidden'); };
const publicCatalog = (row) => ({
  id: row.id, name: row.name, category: row.category, unit: row.unit,
  defaultRateRupees: Number(row.default_rate_rupees),
  defaultPricingMode: row.default_pricing_mode, imagePath: row.image_path,
  sortOrder: row.sort_order, updatedAt: row.updated_at, deletedAt: row.deleted_at,
});
const publicAnnouncement = (row) => ({
  id: row.id, title: row.title, body: row.body, startsAt: row.starts_at,
  endsAt: row.ends_at, shopIds: row.shop_ids ?? [],
  createdAt: row.created_at, updatedAt: row.updated_at, deletedAt: row.deleted_at,
});
const publicAppAnnouncement = (row) => ({
  id: row.id, title: row.title, body: row.body,
  startsAt: row.starts_at, endsAt: row.ends_at,
});
async function transaction(pool, action) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const value = await action(client);
    await client.query('COMMIT');
    return value;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally { client.release(); }
}
async function audit(client, req, action, type, targetId, shopId = null, details = {}) {
  await client.query(`INSERT INTO admin_audit_logs
    (admin_user_id, shop_id, action, target_type, target_id, details)
    VALUES ($1, $2, $3, $4, $5, $6)`,
  [req.admin.id, shopId, action, type, targetId, JSON.stringify(details)]);
}
const catalogColumns = `id, name, category, unit, default_rate_rupees,
  default_pricing_mode, image_path, sort_order, updated_at, deleted_at`;
const announcementColumns = `a.id, a.title, a.body, a.starts_at, a.ends_at,
  a.created_at, a.updated_at, a.deleted_at,
  coalesce(array_agg(t.shop_id) filter (where t.shop_id is not null), '{}') as shop_ids`;

export function adminToolsRouter(pool, requireAdmin, appLimit) {
  const router = express.Router();

  router.get('/v1/admin/dashboard', requireAdmin, async (_req, res) => {
    const [shops, licenses, tickets, ledger, recent, devices, locations] = await Promise.all([
      pool.query('SELECT count(*)::integer AS count FROM shops WHERE deleted_at IS NULL'),
      pool.query(`SELECT count(*)::integer AS total,
        count(*) FILTER (WHERE status = 'active' AND starts_at <= now() AND
          (expires_at IS NULL OR expires_at > now()))::integer AS active,
        count(*) FILTER (WHERE status = 'active' AND expires_at <= now())::integer AS expired
        FROM licenses WHERE deleted_at IS NULL`),
      pool.query(`SELECT count(*)::integer AS count FROM (
        SELECT DISTINCT ON (shop_id) ticket_status FROM support_notes
        WHERE deleted_at IS NULL ORDER BY shop_id, created_at DESC, id DESC
      ) latest WHERE ticket_status <> 'resolved'`),
      pool.query(`SELECT coalesce(sum(CASE entry_type WHEN 'charge' THEN amount_rupees
        WHEN 'refund' THEN amount_rupees ELSE -amount_rupees END), 0)::text AS balance
        FROM admin_payments WHERE deleted_at IS NULL`),
      pool.query(`SELECT id, shop_name, owner_name, created_at FROM shops
        WHERE deleted_at IS NULL ORDER BY created_at DESC, id DESC LIMIT 5`),
      pool.query(`SELECT count(*)::integer AS activated,
        count(*) FILTER (WHERE last_check_at >= now() - interval '30 days')::integer AS recently_active
        FROM devices WHERE deleted_at IS NULL AND unbound_at IS NULL`),
      pool.query(`SELECT coalesce(nullif(trim(district), ''), 'Unspecified') AS district,
        count(*)::integer AS shops FROM shops WHERE deleted_at IS NULL
        GROUP BY 1 ORDER BY shops DESC, district LIMIT 10`),
    ]);
    res.json({ shops: shops.rows[0].count, totalLicenses: licenses.rows[0].total,
      activeLicenses: licenses.rows[0].active, expiredLicenses: licenses.rows[0].expired,
      activatedDevices: devices.rows[0].activated,
      recentlyActiveDevices: devices.rows[0].recently_active,
      openTickets: tickets.rows[0].count, balanceRupees: ledger.rows[0].balance,
      districts: locations.rows.map((row) => ({ name: row.district, shops: row.shops })),
      recentShops: recent.rows.map((row) => ({ id: row.id, shopName: row.shop_name,
        ownerName: row.owner_name, createdAt: row.created_at })) });
  });

  router.get('/v1/admin/support/tickets', requireAdmin, async (req, res) => {
    const { status } = ticketInput.parse(req.query);
    const result = await pool.query(`SELECT s.id AS shop_id, s.shop_name,
      d.last_sync_at, d.app_version AS last_app_version,
      (SELECT count(*)::integer FROM bookings b
        WHERE b.shop_id = s.id AND b.deleted_at IS NULL) AS bookings_count,
      n.id AS note_id, n.note, n.ticket_status, n.created_at, a.email AS author_email
      FROM shops s JOIN LATERAL (
        SELECT id, note, ticket_status, created_at, admin_user_id FROM support_notes
        WHERE shop_id = s.id AND deleted_at IS NULL ORDER BY created_at DESC, id DESC LIMIT 1
      ) n ON true JOIN admin_users a ON a.id = n.admin_user_id
      LEFT JOIN LATERAL (
        SELECT last_sync_at, app_version FROM devices
        WHERE shop_id = s.id AND deleted_at IS NULL AND unbound_at IS NULL
        ORDER BY last_check_at DESC NULLS LAST, created_at DESC LIMIT 1
      ) d ON true
      WHERE s.deleted_at IS NULL AND ($1::text IS NULL OR n.ticket_status = $1)
      ORDER BY n.created_at DESC, n.id DESC LIMIT 100`, [status ?? null]);
    res.json({ tickets: result.rows.map((row) => ({ shopId: row.shop_id,
      shopName: row.shop_name, noteId: row.note_id, note: row.note,
      status: row.ticket_status, createdAt: row.created_at,
      authorEmail: row.author_email, lastSyncAt: row.last_sync_at,
      lastAppVersion: row.last_app_version,
      bookingsCount: row.bookings_count })) });
  });

  router.get('/v1/admin/catalog', requireAdmin, async (_req, res) => {
    const result = await pool.query(`SELECT ${catalogColumns} FROM master_items
      ORDER BY deleted_at NULLS FIRST, sort_order, name, id LIMIT 1000`);
    res.json({ items: result.rows.map(publicCatalog) });
  });
  router.post('/v1/admin/catalog', requireAdmin, async (req, res) => {
    onlySuper(req);
    const data = catalogInput.parse(req.body);
    const item = await transaction(pool, async (client) => {
      const result = await client.query(`INSERT INTO master_items
        (name, category, unit, default_rate_rupees, default_pricing_mode, image_path, sort_order)
        VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING ${catalogColumns}`,
      [data.name, data.category, data.unit, data.defaultRateRupees,
        data.defaultPricingMode, data.imagePath, data.sortOrder]);
      await audit(client, req, 'catalog.create', 'master_item', result.rows[0].id);
      return publicCatalog(result.rows[0]);
    });
    res.status(201).json({ item });
  });
  router.patch('/v1/admin/catalog/:id', requireAdmin, async (req, res) => {
    onlySuper(req);
    const itemId = id.parse(req.params.id);
    const data = catalogUpdate.parse(req.body);
    const columns = { name: 'name', category: 'category', unit: 'unit',
      defaultRateRupees: 'default_rate_rupees', defaultPricingMode: 'default_pricing_mode',
      imagePath: 'image_path', sortOrder: 'sort_order' };
    const entries = Object.entries(data);
    const item = await transaction(pool, async (client) => {
      const result = await client.query(`UPDATE master_items SET
        ${entries.map(([key], index) => `${columns[key]} = $${index + 2}`).join(', ')},
        updated_at = now() WHERE id = $1 AND deleted_at IS NULL
        RETURNING ${catalogColumns}`, [itemId, ...entries.map((entry) => entry[1])]);
      if (!result.rowCount) fail(404, 'not_found');
      await audit(client, req, 'catalog.update', 'master_item', itemId, null, { fields: Object.keys(data) });
      return publicCatalog(result.rows[0]);
    });
    res.json({ item });
  });
  for (const [operation, deleted] of [['archive', true], ['restore', false]]) {
    router.post(`/v1/admin/catalog/:id/${operation}`, requireAdmin, async (req, res) => {
      onlySuper(req);
      const itemId = id.parse(req.params.id);
      const item = await transaction(pool, async (client) => {
        const result = await client.query(`UPDATE master_items SET
          deleted_at = ${deleted ? 'now()' : 'NULL'}, updated_at = now()
          WHERE id = $1 AND deleted_at IS ${deleted ? 'NULL' : 'NOT NULL'}
          RETURNING ${catalogColumns}`, [itemId]);
        if (!result.rowCount) fail(404, 'not_found');
        await audit(client, req, `catalog.${operation}`, 'master_item', itemId);
        return publicCatalog(result.rows[0]);
      });
      res.json({ item });
    });
  }

  router.get('/v1/admin/versions', requireAdmin, async (_req, res) => {
    const result = await pool.query(`SELECT platform, minimum_version, force_update_message,
      updated_at FROM app_versions WHERE deleted_at IS NULL ORDER BY platform`);
    res.json({ versions: result.rows.map((row) => ({ platform: row.platform,
      minimumVersion: row.minimum_version, forceUpdateMessage: row.force_update_message,
      updatedAt: row.updated_at })) });
  });
  router.put('/v1/admin/versions/:platform', requireAdmin, async (req, res) => {
    onlySuper(req);
    const platform = z.enum(['android', 'web', 'ios']).parse(req.params.platform);
    const data = versionInput.parse(req.body);
    const version = await transaction(pool, async (client) => {
      const result = await client.query(`INSERT INTO app_versions
        (platform, minimum_version, force_update_message)
        VALUES ($1, $2, $3) ON CONFLICT (platform) DO UPDATE SET
        minimum_version = excluded.minimum_version,
        force_update_message = excluded.force_update_message,
        deleted_at = NULL, updated_at = now()
        RETURNING id, platform, minimum_version, force_update_message, updated_at`,
      [platform, data.minimumVersion, data.forceUpdateMessage]);
      await audit(client, req, 'version.update', 'app_version', result.rows[0].id,
        null, { platform, minimumVersion: data.minimumVersion });
      return { platform, minimumVersion: result.rows[0].minimum_version,
        forceUpdateMessage: result.rows[0].force_update_message,
        updatedAt: result.rows[0].updated_at };
    });
    res.json({ version });
  });

  router.get('/v1/admin/announcements', requireAdmin, async (_req, res) => {
    const result = await pool.query(`SELECT ${announcementColumns} FROM announcements a
      LEFT JOIN announcement_targets t ON t.announcement_id = a.id
      GROUP BY a.id ORDER BY a.created_at DESC, a.id DESC LIMIT 200`);
    res.json({ announcements: result.rows.map(publicAnnouncement) });
  });
  async function saveAnnouncement(req, res, creating) {
    onlySuper(req);
    const announcementId = creating ? null : id.parse(req.params.id);
    const data = (creating ? announcementInput : announcementUpdate).parse(req.body);
    const item = await transaction(pool, async (client) => {
      let row;
      if (creating) {
        row = (await client.query(`INSERT INTO announcements
          (title, body, starts_at, ends_at, created_by_admin_id)
          VALUES ($1, $2, $3, $4, $5) RETURNING id`,
        [data.title, data.body, data.startsAt, data.endsAt, req.admin.id])).rows[0];
      } else {
        const current = await client.query(`SELECT starts_at, ends_at FROM announcements
          WHERE id = $1 AND deleted_at IS NULL FOR UPDATE`, [announcementId]);
        if (!current.rowCount) fail(404, 'not_found');
        announcementInput.parse({
          title: data.title ?? 'Existing title', body: data.body ?? 'Existing body',
          startsAt: data.startsAt ?? current.rows[0].starts_at.toISOString(),
          endsAt: data.endsAt === undefined ? current.rows[0].ends_at?.toISOString() ?? null : data.endsAt,
          shopIds: data.shopIds ?? [],
        });
        const columns = { title: 'title', body: 'body', startsAt: 'starts_at', endsAt: 'ends_at' };
        const entries = Object.entries(data).filter(([key]) => key !== 'shopIds');
        const update = entries.length ? entries.map(([key], index) => `${columns[key]} = $${index + 2}`).join(', ') + ',' : '';
        const result = await client.query(`UPDATE announcements SET ${update}
          updated_at = now() WHERE id = $1 AND deleted_at IS NULL RETURNING id`,
        [announcementId, ...entries.map((entry) => entry[1])]);
        if (!result.rowCount) fail(404, 'not_found');
        row = result.rows[0];
      }
      if (data.shopIds) {
        const valid = await client.query(`SELECT count(*)::integer AS count FROM shops
          WHERE id = ANY($1::uuid[]) AND deleted_at IS NULL`, [data.shopIds]);
        if (valid.rows[0].count !== data.shopIds.length) fail(400, 'invalid_targets');
        await client.query('DELETE FROM announcement_targets WHERE announcement_id = $1', [row.id]);
        for (const shopId of data.shopIds) {
          await client.query(`INSERT INTO announcement_targets (announcement_id, shop_id)
            VALUES ($1, $2)`, [row.id, shopId]);
        }
      }
      const result = await client.query(`SELECT ${announcementColumns} FROM announcements a
        LEFT JOIN announcement_targets t ON t.announcement_id = a.id
        WHERE a.id = $1 GROUP BY a.id`, [row.id]);
      await audit(client, req, creating ? 'announcement.create' : 'announcement.update',
        'announcement', row.id, null, { fields: Object.keys(data) });
      return publicAnnouncement(result.rows[0]);
    });
    res.status(creating ? 201 : 200).json({ announcement: item });
  }
  router.post('/v1/admin/announcements', requireAdmin, (req, res) => saveAnnouncement(req, res, true));
  router.patch('/v1/admin/announcements/:id', requireAdmin, (req, res) => saveAnnouncement(req, res, false));
  router.post('/v1/admin/announcements/:id/archive', requireAdmin, async (req, res) => {
    onlySuper(req);
    const announcementId = id.parse(req.params.id);
    await transaction(pool, async (client) => {
      const result = await client.query(`UPDATE announcements SET deleted_at = now(),
        updated_at = now() WHERE id = $1 AND deleted_at IS NULL RETURNING id`, [announcementId]);
      if (!result.rowCount) fail(404, 'not_found');
      await audit(client, req, 'announcement.archive', 'announcement', announcementId);
    });
    res.status(204).end();
  });

  router.get('/v1/admin/audit', requireAdmin, async (req, res) => {
    onlySuper(req);
    const { page, shopId } = auditInput.parse(req.query);
    const result = await pool.query(`SELECT l.id, l.action, l.target_type, l.target_id,
      l.details, l.occurred_at, a.email AS admin_email, s.shop_name
      FROM admin_audit_logs l JOIN admin_users a ON a.id = l.admin_user_id
      LEFT JOIN shops s ON s.id = l.shop_id
      WHERE l.deleted_at IS NULL AND ($1::uuid IS NULL OR l.shop_id = $1)
      ORDER BY l.occurred_at DESC, l.id DESC LIMIT 50 OFFSET $2`,
    [shopId ?? null, (page - 1) * 50]);
    res.json({ page, entries: result.rows.map((row) => ({ id: row.id,
      action: row.action, targetType: row.target_type, targetId: row.target_id,
      details: row.details, occurredAt: row.occurred_at,
      adminEmail: row.admin_email, shopName: row.shop_name })) });
  });

  // A licensed device receives only its shop's active announcements and the
  // global catalog. Local item prices and booking snapshots remain shop-owned.
  router.get('/v1/app/admin-feed', appLimit, requireAppDevice(pool), async (req, res) => {
    const platform = z.enum(['android', 'web', 'ios']).parse(req.query.platform);
    const [catalog, version, announcements] = await Promise.all([
      pool.query(`SELECT ${catalogColumns} FROM master_items
        ORDER BY sort_order, name, id LIMIT 1000`),
      pool.query(`SELECT minimum_version, force_update_message FROM app_versions
        WHERE platform = $1 AND deleted_at IS NULL`, [platform]),
      pool.query(`SELECT a.id, a.title, a.body, a.starts_at, a.ends_at
        FROM announcements a
        WHERE a.deleted_at IS NULL AND a.starts_at <= now() AND
          (a.ends_at IS NULL OR a.ends_at > now()) AND
          (NOT EXISTS (SELECT 1 FROM announcement_targets x WHERE x.announcement_id = a.id)
           OR EXISTS (SELECT 1 FROM announcement_targets x
             WHERE x.announcement_id = a.id AND x.shop_id = $1))
        ORDER BY a.starts_at DESC, a.id DESC LIMIT 20`, [req.shopId]),
    ]);
    res.json({ catalog: catalog.rows.map(publicCatalog),
      version: version.rowCount ? { minimumVersion: version.rows[0].minimum_version,
        forceUpdateMessage: version.rows[0].force_update_message } : null,
      announcements: announcements.rows.map(publicAppAnnouncement) });
  });
  return router;
}

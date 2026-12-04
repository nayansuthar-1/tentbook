import express from 'express';
import { z } from 'zod';
import { withShop } from './db.js';
import { requireAppDevice } from './app_profile.js';

const cursorInput = z.object({
  cursor: z.coerce.number().int().safe().min(0).default(0),
  limit: z.coerce.number().int().min(1).max(200).default(100),
}).strict();
const customerInput = z.object({
  name: z.string().trim().min(1).max(160),
  phone: z.string().trim().max(20).nullable(),
  address: z.string().trim().max(500).nullable(),
}).strict();
const itemInput = z.object({
  masterItemId: z.uuid().nullable(),
  name: z.string().trim().min(1).max(160),
  unit: z.string().trim().min(1).max(40),
  stockQuantity: z.number().int().min(0).max(1000000),
  pricingMode: z.enum(['per_day', 'per_event']),
  rateRupees: z.number().int().safe().min(0).max(1000000000),
  lossChargeRupees: z.number().int().safe().min(0).max(1000000000),
  imagePath: z.string().max(700000)
    .regex(/^(assets\/catalog\/[a-z]+\.png|data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+)$/)
    .nullable(),
  isActive: z.boolean(),
}).strict();
const changeInput = z.object({
  entityType: z.enum(['customer', 'item']),
  id: z.uuid(),
  baseVersion: z.number().int().safe().min(0),
  operation: z.enum(['upsert', 'delete']),
  data: z.union([customerInput, itemInput]).optional(),
}).strict().refine((value) => value.operation !== 'upsert' || value.data != null);
const pushInput = z.object({ changes: z.array(changeInput).min(1).max(50) }).strict();

async function latest(client, shopId, type, id) {
  const result = await client.query(`SELECT version, payload FROM sync_changes
    WHERE shop_id = $1 AND entity_type = $2 AND entity_id = $3
    ORDER BY version DESC LIMIT 1`, [shopId, type, id]);
  return result.rows[0] ?? null;
}

function sameCustomer(row, input) {
  if (input.operation === 'delete') return row?.deleted_at != null;
  return row?.deleted_at == null && row?.name === input.data.name &&
    row?.phone === input.data.phone && row?.address === input.data.address;
}

function sameItem(row, input) {
  if (input.operation === 'delete') return row?.deleted_at != null;
  const data = input.data;
  return row?.deleted_at == null && row?.master_item_id === data.masterItemId &&
    row?.name === data.name && row?.unit === data.unit &&
    row?.stock_quantity === data.stockQuantity && row?.pricing_mode === data.pricingMode &&
    Number(row?.rate_rupees) === data.rateRupees &&
    Number(row?.loss_charge_rupees) === data.lossChargeRupees &&
    row?.image_path === data.imagePath && row?.is_active === data.isActive;
}

export function syncRouter(pool, appLimit) {
  const router = express.Router();
  const requireDevice = requireAppDevice(pool);

  router.get('/v1/sync/pull', appLimit, requireDevice, async (req, res) => {
    const input = cursorInput.parse(req.query);
    const result = await withShop(pool, req.shopId, (client) =>
      client.query(`SELECT version, entity_type, entity_id, payload FROM sync_changes
        WHERE shop_id = $1 AND version > $2 ORDER BY version LIMIT $3`,
      [req.shopId, input.cursor, input.limit + 1]));
    const rows = result.rows.slice(0, input.limit);
    res.json({
      changes: rows.map((row) => ({
        version: Number(row.version), entityType: row.entity_type,
        id: row.entity_id, data: row.payload,
      })),
      nextCursor: rows.length ? Number(rows[rows.length - 1].version) : input.cursor,
      hasMore: result.rows.length > input.limit,
    });
  });

  router.post('/v1/sync/push', appLimit, requireDevice, async (req, res) => {
    const input = pushInput.parse(req.body);
    const results = await withShop(pool, req.shopId, async (client) => {
      const output = [];
      for (const change of input.changes) {
        if (change.entityType === 'item' && change.operation === 'upsert') {
          change.data = itemInput.parse(change.data);
          if (change.data.masterItemId) {
            const master = await client.query('SELECT id FROM master_items WHERE id = $1',
              [change.data.masterItemId]);
            if (!master.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: 0, serverRecord: null });
              continue;
            }
          }
        } else if (change.entityType === 'customer' && change.operation === 'upsert') {
          change.data = customerInput.parse(change.data);
        }
        await client.query('SELECT pg_advisory_xact_lock(hashtextextended($1, 0))',
          [`${req.shopId}:${change.entityType}:${change.id}`]);
        const table = change.entityType === 'item' ? 'items' : 'customers';
        const current = await client.query(`SELECT * FROM ${table}
          WHERE shop_id = $1 AND id = $2 FOR UPDATE`, [req.shopId, change.id]);
        const row = current.rows[0] ?? null;
        const previous = await latest(client, req.shopId, change.entityType, change.id);
        const serverVersion = previous ? Number(previous.version) : 0;
        if ((change.entityType === 'item' ? sameItem(row, change) : sameCustomer(row, change))) {
          output.push({ id: change.id, status: 'applied', version: serverVersion });
          continue;
        }
        if (change.baseVersion !== serverVersion) {
          output.push({ id: change.id, status: 'conflict', version: serverVersion,
            serverRecord: previous?.payload ?? null });
          continue;
        }
        if (change.operation === 'delete') {
          if (row) await client.query(`UPDATE ${table} SET deleted_at = now(), updated_at = now()
            WHERE shop_id = $1 AND id = $2`, [req.shopId, change.id]);
        } else if (change.entityType === 'item') {
          const d = change.data;
          if (row) {
            await client.query(`UPDATE items SET master_item_id=$3, name=$4, unit=$5,
              stock_quantity=$6, pricing_mode=$7, rate_rupees=$8, loss_charge_rupees=$9,
              image_path=$10, is_active=$11, deleted_at=null, updated_at=now()
              WHERE shop_id=$1 AND id=$2`, [req.shopId, change.id, d.masterItemId,
              d.name, d.unit, d.stockQuantity, d.pricingMode, d.rateRupees,
              d.lossChargeRupees, d.imagePath, d.isActive]);
          } else {
            const inserted = await client.query(`INSERT INTO items
              (id, shop_id, master_item_id, name, unit, stock_quantity, pricing_mode,
               rate_rupees, loss_charge_rupees, image_path, is_active)
              VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
              ON CONFLICT (id) DO NOTHING RETURNING id`, [change.id, req.shopId,
              d.masterItemId, d.name, d.unit, d.stockQuantity, d.pricingMode,
              d.rateRupees, d.lossChargeRupees, d.imagePath, d.isActive]);
            if (!inserted.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: 0, serverRecord: null });
              continue;
            }
          }
        } else if (row) {
          await client.query(`UPDATE customers SET name = $3, phone = $4, address = $5,
            deleted_at = null, updated_at = now() WHERE shop_id = $1 AND id = $2`,
          [req.shopId, change.id, change.data.name, change.data.phone, change.data.address]);
        } else {
          const inserted = await client.query(`INSERT INTO customers (id, shop_id, name, phone, address)
            VALUES ($1, $2, $3, $4, $5) ON CONFLICT (id) DO NOTHING RETURNING id`,
          [change.id, req.shopId, change.data.name, change.data.phone, change.data.address]);
          if (!inserted.rowCount) {
            output.push({ id: change.id, status: 'conflict', version: 0,
              serverRecord: null });
            continue;
          }
        }
        const latestChange = await latest(client, req.shopId, change.entityType, change.id);
        output.push({ id: change.id, status: 'applied',
          version: latestChange ? Number(latestChange.version) : 0 });
      }
      return output;
    });
    res.json({ results });
  });
  return router;
}

import express from 'express';
import { isDeepStrictEqual } from 'node:util';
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
const dateInput = z.iso.date();
const bookingInput = z.object({
  customerId: z.uuid(),
  venue: z.string().trim().max(500).nullable(),
  eventType: z.enum(['wedding', 'mundan', 'feast', 'other']),
  eventStartDate: dateInput,
  eventEndDate: dateInput,
  deliveryAt: z.iso.datetime({ offset: true }).nullable(),
  expectedReturnAt: z.iso.datetime({ offset: true }).nullable(),
  status: z.enum(['draft', 'confirmed', 'cancelled']),
  cancellationReason: z.string().trim().min(1).max(500).nullable(),
  notes: z.string().trim().max(2000).nullable(),
}).strict().superRefine((data, ctx) => {
  if (data.eventEndDate < data.eventStartDate ||
      (data.deliveryAt && data.expectedReturnAt &&
       Date.parse(data.expectedReturnAt) < Date.parse(data.deliveryAt)) ||
      (data.status === 'cancelled') !== (data.cancellationReason != null)) {
    ctx.addIssue({ code: 'custom', message: 'Invalid booking dates or cancellation' });
  }
});
const bookingItemInput = z.object({
  bookingId: z.uuid(),
  itemId: z.uuid().nullable(),
  oneOffName: z.string().trim().min(1).max(160).nullable(),
  oneOffImagePath: z.string().max(700000)
    .regex(/^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$/).nullable(),
  unit: z.string().trim().min(1).max(40),
  quantity: z.number().int().min(1).max(1000000),
  rateRupees: z.number().int().safe().min(0).max(1000000000),
  lossChargeRupees: z.number().int().safe().min(0).max(1000000000),
  pricingMode: z.enum(['per_day', 'per_event']),
}).strict().refine((data) => data.itemId == null
  ? data.oneOffName != null : data.oneOffName == null && data.oneOffImagePath == null);
const dispatchInput = z.object({
  bookingId: z.uuid(),
  staffName: z.string().trim().min(1).max(160),
  customerRepresentative: z.string().trim().min(1).max(160),
  proofImagePath: z.string().max(700000)
    .regex(/^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$/).nullable(),
  dispatchedAt: z.iso.datetime({ offset: true }),
  lines: z.array(z.object({
    id: z.uuid(), bookingItemId: z.uuid(),
    quantity: z.number().int().min(1).max(1000000),
  }).strict()).min(1).max(500),
}).strict().refine((data) =>
  new Set(data.lines.map((line) => line.bookingItemId)).size === data.lines.length &&
  new Set(data.lines.map((line) => line.id)).size === data.lines.length);
const returnInput = z.object({
  bookingId: z.uuid(),
  staffName: z.string().trim().min(1).max(160),
  returnedAt: z.iso.datetime({ offset: true }),
  notes: z.string().trim().min(1).max(2000).nullable(),
  lines: z.array(z.object({
    id: z.uuid(), bookingItemId: z.uuid(),
    returnedQuantity: z.number().int().min(0).max(1000000),
    damagedQuantity: z.number().int().min(0).max(1000000),
    lostQuantity: z.number().int().min(0).max(1000000),
    chargeOverrideRupees: z.number().int().safe().min(0).max(1000000000).nullable(),
    chargeWaived: z.boolean(),
  }).strict().refine((line) => line.damagedQuantity <= line.returnedQuantity &&
    line.returnedQuantity + line.lostQuantity > 0 &&
    !(line.chargeWaived && line.chargeOverrideRupees != null))).min(1).max(500),
}).strict().refine((data) =>
  new Set(data.lines.map((line) => line.bookingItemId)).size === data.lines.length &&
  new Set(data.lines.map((line) => line.id)).size === data.lines.length &&
  (!data.lines.some((line) => line.chargeWaived || line.chargeOverrideRupees != null) ||
    data.notes != null));
const bookingFinanceInput = z.object({
  extraChargesRupees: z.number().int().safe().min(0).max(1000000000),
  discountRupees: z.number().int().safe().min(0).max(1000000000),
  gstEnabled: z.boolean(),
  gstBasisPoints: z.number().int().min(0).max(10000),
  dueDate: dateInput.nullable(),
}).strict();
const paymentInput = z.object({
  bookingId: z.uuid(), kind: z.enum(['advance', 'deposit', 'partial', 'final']),
  amountRupees: z.number().int().safe().min(1).max(1000000000),
  mode: z.enum(['cash', 'upi', 'bank']),
  paidAt: z.iso.datetime({ offset: true }),
  note: z.string().trim().max(2000).nullable(),
}).strict();
function validInvoiceMath(d) {
  const s = d.snapshot;
  const nonnegative = (value) => Number.isSafeInteger(value) && value >= 0;
  if (!Array.isArray(s.lines) || !Array.isArray(s.payments) ||
      ![s.itemsRupees, s.extraChargesRupees, s.discountRupees,
        s.lossRupees, s.taxRupees, s.gstBasisPoints].every(nonnegative) ||
      typeof s.gstEnabled !== 'boolean' || s.gstBasisPoints > 10000) return false;
  if (!s.lines.every((line) => line && typeof line === 'object' &&
      nonnegative(line.amountRupees) &&
      Number.isSafeInteger(line.quantity) && line.quantity > 0 &&
      nonnegative(line.rateRupees) && Number.isSafeInteger(line.days) &&
      line.days > 0 && line.amountRupees ===
        line.quantity * line.rateRupees * line.days) ||
      s.lines.reduce((sum, line) => sum + line.amountRupees, 0) !== s.itemsRupees) {
    return false;
  }
  const taxable = Math.max(0, s.itemsRupees + s.extraChargesRupees +
    s.lossRupees - s.discountRupees);
  const tax = s.gstEnabled
    ? Math.floor((taxable * s.gstBasisPoints + 5000) / 10000) : 0;
  return tax === s.taxRupees && taxable + tax === d.grandTotalRupees &&
    s.payments.every((payment) => payment && typeof payment === 'object' &&
      Number.isSafeInteger(payment.amountRupees)) &&
    s.payments.reduce((sum, payment) => sum + payment.amountRupees, 0) ===
      d.paidRupees;
}
const invoiceInput = z.object({
  bookingId: z.uuid(),
  invoiceNumber: z.string().regex(/^TB-\d{4}-[A-F0-9]{12}$/),
  issuedAt: z.iso.datetime({ offset: true }),
  snapshot: z.record(z.string(), z.unknown()),
  grandTotalRupees: z.number().int().safe().min(0).max(1000000000),
  paidRupees: z.number().int().safe().min(0).max(1000000000),
  dueRupees: z.number().int().safe().min(-1000000000).max(1000000000),
}).strict().refine((d) => d.grandTotalRupees - d.paidRupees === d.dueRupees &&
  JSON.stringify(d.snapshot).length <= 1500000 && validInvoiceMath(d));
const changeInput = z.object({
  entityType: z.enum(['customer', 'item', 'booking', 'booking_item', 'dispatch', 'return',
    'booking_finance', 'payment', 'invoice']),
  id: z.uuid(),
  baseVersion: z.number().int().safe().min(0),
  operation: z.enum(['upsert', 'delete']),
  data: z.union([customerInput, itemInput, bookingInput, bookingItemInput, dispatchInput,
    returnInput, bookingFinanceInput, paymentInput, invoiceInput]).optional(),
}).strict().refine((value) => value.operation !== 'upsert' || value.data != null)
  .refine((value) => !['dispatch', 'return', 'booking_finance', 'payment', 'invoice']
    .includes(value.entityType) || value.operation === 'upsert');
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

function dateKey(value) {
  if (value == null) return null;
  if (!(value instanceof Date)) return value;
  return `${value.getFullYear()}-${String(value.getMonth() + 1).padStart(2, '0')}-${String(value.getDate()).padStart(2, '0')}`;
}

function sameBooking(row, input) {
  if (input.operation === 'delete') return row?.deleted_at != null;
  const d = input.data;
  const sameInstant = (a, b) => a == null && b == null ||
    a != null && b != null && new Date(a).getTime() === Date.parse(b);
  return row?.deleted_at == null && row?.customer_id === d.customerId &&
    row?.venue === d.venue && row?.event_type === d.eventType &&
    dateKey(row?.event_start_date) === d.eventStartDate &&
    dateKey(row?.event_end_date) === d.eventEndDate &&
    sameInstant(row?.delivery_at, d.deliveryAt) &&
    sameInstant(row?.expected_return_at, d.expectedReturnAt) &&
    row?.status === d.status && row?.cancellation_reason === d.cancellationReason &&
    row?.notes === d.notes;
}

function sameBookingItem(row, input) {
  if (input.operation === 'delete') return row?.deleted_at != null;
  const d = input.data;
  return row?.deleted_at == null && row?.booking_id === d.bookingId &&
    row?.item_id === d.itemId && row?.one_off_name === d.oneOffName &&
    row?.one_off_image_path === d.oneOffImagePath && row?.unit === d.unit &&
    row?.quantity === d.quantity && Number(row?.rate_rupees) === d.rateRupees &&
    Number(row?.loss_charge_rupees) === d.lossChargeRupees &&
    row?.pricing_mode === d.pricingMode;
}

function allowedBookingChange(row, change) {
  if (!row) return change.operation === 'upsert';
  if (row.status === 'dispatched' || row.status === 'returned' ||
      row.status === 'closed') return false;
  if (change.operation === 'delete') return true;
  if (row.status === 'cancelled') return false;
  return change.data.status === row.status ||
    row.status === 'draft' && ['confirmed', 'cancelled'].includes(change.data.status) ||
    row.status === 'confirmed' && change.data.status === 'cancelled';
}

export function syncRouter(pool, appLimit, staffAuth) {
  const router = express.Router();
  const requireDevice = requireAppDevice(pool);

  router.get('/v1/sync/pull', appLimit, requireDevice, staffAuth, async (req, res) => {
    if (req.staff.role === 'staff') return res.status(403).json({ error: 'forbidden' });
    const input = cursorInput.parse(req.query);
    const result = await withShop(pool, req.shopId, (client) =>
      client.query(`SELECT version, entity_type, entity_id, payload FROM sync_changes
        WHERE shop_id = $1 AND version > $2 ORDER BY version LIMIT $3`,
      [req.shopId, input.cursor, input.limit + 1]));
    await pool.query(`UPDATE devices SET last_sync_at = now()
      WHERE shop_id = $1 AND device_id_hash = $2 AND unbound_at IS NULL AND deleted_at IS NULL`,
    [req.shopId, req.deviceHash]);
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

  router.post('/v1/sync/push', appLimit, requireDevice, staffAuth, async (req, res) => {
    const input = pushInput.parse(req.body);
    if (req.staff.role === 'staff' && input.changes.some((change) =>
      !['dispatch', 'return'].includes(change.entityType))) {
      return res.status(403).json({ error: 'forbidden' });
    }
    const results = await withShop(pool, req.shopId, async (client) => {
      await client.query("SELECT set_config('tentbook.staff_id', $1, true)",
        [req.staff.id ?? '']);
      if (req.staff.role === 'staff') {
        for (const change of input.changes) {
          const assigned = await client.query(`SELECT 1 FROM booking_assignments
            WHERE shop_id=$1 AND booking_id=$2 AND staff_id=$3`,
          [req.shopId, change.data.bookingId, req.staff.id]);
          if (!assigned.rowCount) return { forbidden: true };
        }
      }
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
        } else if (change.entityType === 'booking' && change.operation === 'upsert') {
          change.data = bookingInput.parse(change.data);
        } else if (change.entityType === 'booking_item' && change.operation === 'upsert') {
          change.data = bookingItemInput.parse(change.data);
        } else if (change.entityType === 'dispatch') {
          change.data = dispatchInput.parse(change.data);
        } else if (change.entityType === 'return') {
          change.data = returnInput.parse(change.data);
        } else if (change.entityType === 'booking_finance') {
          change.data = bookingFinanceInput.parse(change.data);
        } else if (change.entityType === 'payment') {
          change.data = paymentInput.parse(change.data);
        } else if (change.entityType === 'invoice') {
          change.data = invoiceInput.parse(change.data);
        }
        await client.query('SELECT pg_advisory_xact_lock(hashtextextended($1, 0))',
          [`${req.shopId}:${change.entityType}:${change.id}`]);
        const table = change.entityType === 'item' ? 'items' :
          change.entityType === 'booking' ? 'bookings' :
          change.entityType === 'booking_finance' ? 'bookings' :
          change.entityType === 'booking_item' ? 'booking_items' :
          change.entityType === 'dispatch' ? 'dispatch_records' :
          change.entityType === 'return' ? 'return_records' :
          change.entityType === 'payment' ? 'payments' :
          change.entityType === 'invoice' ? 'invoices' : 'customers';
        const current = await client.query(`SELECT * FROM ${table}
          WHERE shop_id = $1 AND id = $2 FOR UPDATE`, [req.shopId, change.id]);
        const row = current.rows[0] ?? null;
        const previous = await latest(client, req.shopId, change.entityType, change.id);
        const serverVersion = previous ? Number(previous.version) : 0;
        if (change.entityType === 'booking_finance') {
          const d = change.data;
          if (!row || row.deleted_at || row.status === 'cancelled') {
            output.push({ id: change.id, status: 'conflict', version: serverVersion });
            continue;
          }
          if (Number(row.extra_charges_rupees) !== d.extraChargesRupees ||
              Number(row.discount_rupees) !== d.discountRupees ||
              row.gst_enabled !== d.gstEnabled ||
              row.gst_basis_points !== d.gstBasisPoints ||
              dateKey(row.due_date) !== d.dueDate) {
            await client.query(`UPDATE bookings SET extra_charges_rupees=$3,
              discount_rupees=$4, gst_enabled=$5, gst_basis_points=$6,
              due_date=$7, updated_at=now() WHERE shop_id=$1 AND id=$2`,
            [req.shopId, change.id, d.extraChargesRupees, d.discountRupees,
              d.gstEnabled, d.gstBasisPoints, d.dueDate]);
          }
          const saved = await latest(client, req.shopId, 'booking', change.id);
          output.push({ id: change.id, status: 'applied',
            version: Number(saved?.version ?? 0) });
          continue;
        }
        if (change.entityType === 'payment' || change.entityType === 'invoice') {
          const d = change.data;
          if (row) {
            const identical = change.entityType === 'payment'
              ? row.booking_id === d.bookingId && row.kind === d.kind &&
                Number(row.amount_rupees) === d.amountRupees && row.mode === d.mode &&
                row.note === d.note && new Date(row.paid_at).getTime() === Date.parse(d.paidAt)
              : row.booking_id === d.bookingId && row.invoice_number === d.invoiceNumber &&
                Number(row.grand_total_rupees) === d.grandTotalRupees &&
                Number(row.paid_rupees) === d.paidRupees &&
                Number(row.due_rupees) === d.dueRupees &&
                new Date(row.issued_at).getTime() === Date.parse(d.issuedAt) &&
                isDeepStrictEqual(row.snapshot, d.snapshot);
            output.push({ id: change.id, status: identical ? 'applied' : 'conflict',
              version: serverVersion });
            continue;
          }
          const booking = await client.query(`SELECT id FROM bookings WHERE shop_id=$1
            AND id=$2 AND deleted_at IS NULL AND status <> 'cancelled'`,
          [req.shopId, d.bookingId]);
          if (!booking.rowCount) {
            output.push({ id: change.id, status: 'conflict', version: 0 });
            continue;
          }
          if (change.entityType === 'payment') {
            await client.query(`INSERT INTO payments
              (id,shop_id,booking_id,kind,amount_rupees,mode,paid_at,note)
              VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
            [change.id, req.shopId, d.bookingId, d.kind,
              d.amountRupees, d.mode, d.paidAt, d.note]);
          } else {
            const used = await client.query(`SELECT id FROM invoices WHERE shop_id=$1
              AND invoice_number=$2`, [req.shopId, d.invoiceNumber]);
            if (used.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: 0 });
              continue;
            }
            await client.query(`INSERT INTO invoices
              (id,shop_id,booking_id,invoice_number,issued_at,snapshot,
               grand_total_rupees,paid_rupees,due_rupees)
              VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`,
            [change.id, req.shopId, d.bookingId, d.invoiceNumber, d.issuedAt,
              JSON.stringify(d.snapshot), d.grandTotalRupees,
              d.paidRupees, d.dueRupees]);
          }
          const saved = await latest(client, req.shopId, change.entityType, change.id);
          output.push({ id: change.id, status: 'applied',
            version: Number(saved?.version ?? 0) });
          continue;
        }
        if (change.entityType === 'dispatch' && row) {
          const prior = previous?.payload;
          const d = change.data;
          const same = prior && prior.bookingId === d.bookingId &&
            (req.staff.id ? prior.staffId === req.staff.id :
              prior.staffName === d.staffName) &&
            prior.customerRepresentative === d.customerRepresentative &&
            prior.proofImagePath === d.proofImagePath &&
            Date.parse(prior.dispatchedAt) === Date.parse(d.dispatchedAt) &&
            prior.lines.length === d.lines.length && d.lines.every((line) =>
              prior.lines.some((saved) => saved.id === line.id &&
                saved.bookingItemId === line.bookingItemId && saved.quantity === line.quantity));
          output.push({ id: change.id, status: same ? 'applied' : 'conflict',
            version: serverVersion, ...(!same ? { serverRecord: prior ?? null } : {}) });
          continue;
        }
        if (change.entityType === 'return' && row) {
          const prior = previous?.payload;
          const d = change.data;
          const same = prior && prior.bookingId === d.bookingId &&
            (req.staff.id ? prior.staffId === req.staff.id :
              prior.staffName === d.staffName) && prior.notes === d.notes &&
            Date.parse(prior.returnedAt) === Date.parse(d.returnedAt) &&
            prior.lines.length === d.lines.length && d.lines.every((line) =>
              prior.lines.some((saved) => saved.id === line.id &&
                saved.bookingItemId === line.bookingItemId &&
                saved.returnedQuantity === line.returnedQuantity &&
                saved.damagedQuantity === line.damagedQuantity &&
                saved.lostQuantity === line.lostQuantity &&
                saved.chargeOverrideRupees === line.chargeOverrideRupees &&
                saved.chargeWaived === line.chargeWaived));
          output.push({ id: change.id, status: same ? 'applied' : 'conflict',
            version: serverVersion, ...(!same ? { serverRecord: prior ?? null } : {}) });
          continue;
        }
        if (!['dispatch', 'return'].includes(change.entityType) && (change.entityType === 'item' ? sameItem(row, change) :
             change.entityType === 'booking' ? sameBooking(row, change) :
             change.entityType === 'booking_item' ? sameBookingItem(row, change) :
             sameCustomer(row, change))) {
          output.push({ id: change.id, status: 'applied', version: serverVersion });
          continue;
        }
        if (change.baseVersion !== serverVersion) {
          output.push({ id: change.id, status: 'conflict', version: serverVersion,
            serverRecord: previous?.payload ?? null });
          continue;
        }
        if (change.entityType === 'booking') {
          if (!allowedBookingChange(row, change)) {
            output.push({ id: change.id, status: 'conflict', version: serverVersion,
              serverRecord: previous?.payload ?? null });
            continue;
          }
          if (change.operation === 'upsert') {
            const customer = await client.query(`SELECT id FROM customers
              WHERE shop_id = $1 AND id = $2 AND deleted_at IS NULL`,
            [req.shopId, change.data.customerId]);
            if (!customer.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: serverVersion,
                serverRecord: previous?.payload ?? null });
              continue;
            }
          }
        }
        if (change.entityType === 'booking_item') {
          if (change.operation === 'delete' && !row) {
            output.push({ id: change.id, status: 'applied', version: 0 });
            continue;
          }
          if (change.operation === 'delete') {
            // Line tombstones may arrive after their booking's tombstone.
            await client.query(`UPDATE booking_items SET deleted_at=now(),
              updated_at=now() WHERE shop_id=$1 AND id=$2`,
            [req.shopId, change.id]);
            const latestChange = await latest(client, req.shopId, change.entityType, change.id);
            output.push({ id: change.id, status: 'applied',
              version: latestChange ? Number(latestChange.version) : 0 });
            continue;
          }
          const bookingId = change.operation === 'upsert' ? change.data.bookingId : row?.booking_id;
          const booking = bookingId ? await client.query(`SELECT id, status FROM bookings
            WHERE shop_id=$1 AND id=$2 AND deleted_at IS NULL`,
          [req.shopId, bookingId]) : { rows: [] };
          if (!booking.rows[0] || !['draft', 'confirmed'].includes(booking.rows[0].status) ||
              row && change.operation === 'upsert' && row.booking_id !== bookingId) {
            output.push({ id: change.id, status: 'conflict', version: serverVersion,
              serverRecord: previous?.payload ?? null });
            continue;
          }
          if (change.operation === 'upsert' && change.data.itemId) {
            const item = await client.query(`SELECT id FROM items WHERE shop_id=$1 AND id=$2
              AND deleted_at IS NULL AND (is_active OR $3::boolean)`,
            [req.shopId, change.data.itemId, row?.item_id === change.data.itemId]);
            if (!item.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: serverVersion,
                serverRecord: previous?.payload ?? null });
              continue;
            }
            const duplicate = await client.query(`SELECT id FROM booking_items
              WHERE shop_id=$1 AND booking_id=$2 AND item_id=$3 AND id<>$4
                AND deleted_at IS NULL`,
            [req.shopId, bookingId, change.data.itemId, change.id]);
            if (duplicate.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: serverVersion,
                serverRecord: previous?.payload ?? null });
              continue;
            }
          }
        }
        if (change.entityType === 'dispatch') {
          const d = change.data;
          const booking = await client.query(`SELECT status FROM bookings
            WHERE shop_id=$1 AND id=$2 AND deleted_at IS NULL FOR UPDATE`,
          [req.shopId, d.bookingId]);
          const other = await client.query(`SELECT id FROM dispatch_records
            WHERE shop_id=$1 AND booking_id=$2 AND deleted_at IS NULL`,
          [req.shopId, d.bookingId]);
          const booked = await client.query(`SELECT id, quantity FROM booking_items
            WHERE shop_id=$1 AND booking_id=$2 AND deleted_at IS NULL`,
          [req.shopId, d.bookingId]);
          const counts = new Map(booked.rows.map((line) => [line.id, line.quantity]));
          if (booking.rows[0]?.status !== 'confirmed' || other.rowCount ||
              d.lines.some((line) => !counts.has(line.bookingItemId) ||
                line.quantity > counts.get(line.bookingItemId))) {
            output.push({ id: change.id, status: 'conflict', version: serverVersion,
              serverRecord: previous?.payload ?? null });
            continue;
          }
          const inserted = await client.query(`INSERT INTO dispatch_records
            (id,shop_id,booking_id,staff_id,staff_name,customer_representative,proof_image_path,dispatched_at)
            VALUES ($1,$2,$3,$4,$5,$6,$7,$8) ON CONFLICT (id) DO NOTHING RETURNING id`,
          [change.id, req.shopId, d.bookingId, req.staff.id,
            req.staff.name ?? d.staffName,
            d.customerRepresentative, d.proofImagePath, d.dispatchedAt]);
          if (!inserted.rowCount) {
            output.push({ id: change.id, status: 'conflict', version: 0,
              serverRecord: null });
            continue;
          }
          for (const line of d.lines) {
            await client.query(`INSERT INTO dispatch_lines
              (id,shop_id,booking_id,dispatch_record_id,booking_item_id,quantity)
              VALUES ($1,$2,$3,$4,$5,$6)`,
            [line.id, req.shopId, d.bookingId, change.id,
              line.bookingItemId, line.quantity]);
          }
          await client.query(`UPDATE bookings SET status='dispatched', updated_at=now()
            WHERE shop_id=$1 AND id=$2`, [req.shopId, d.bookingId]);
          const recorded = await client.query(
            'SELECT record_dispatch_sync_change($1,$2) AS version',
            [req.shopId, change.id]);
          output.push({ id: change.id, status: 'applied',
            version: Number(recorded.rows[0].version) });
          continue;
        }
        if (change.entityType === 'return') {
          const d = change.data;
          const booking = await client.query(`SELECT status FROM bookings
            WHERE shop_id=$1 AND id=$2 AND deleted_at IS NULL FOR UPDATE`,
          [req.shopId, d.bookingId]);
          const dispatch = await client.query(`SELECT dl.booking_item_id, dl.quantity
            FROM dispatch_lines dl JOIN dispatch_records dr
              ON dr.shop_id=dl.shop_id AND dr.id=dl.dispatch_record_id
            WHERE dr.shop_id=$1 AND dr.booking_id=$2 AND dr.deleted_at IS NULL
              AND dl.deleted_at IS NULL`, [req.shopId, d.bookingId]);
          const sent = new Map(dispatch.rows.map((line) =>
            [line.booking_item_id, line.quantity]));
          const prior = await client.query(`SELECT rl.booking_item_id,
              sum(rl.returned_quantity)::int AS returned,
              sum(rl.lost_quantity)::int AS lost
            FROM return_lines rl JOIN return_records rr
              ON rr.shop_id=rl.shop_id AND rr.id=rl.return_record_id
            WHERE rr.shop_id=$1 AND rr.booking_id=$2 AND rr.deleted_at IS NULL
              AND rl.deleted_at IS NULL GROUP BY rl.booking_item_id`,
          [req.shopId, d.bookingId]);
          const used = new Map(prior.rows.map((line) =>
            [line.booking_item_id, line.returned + line.lost]));
          if (!['dispatched', 'returned'].includes(booking.rows[0]?.status) ||
              sent.size === 0 || d.lines.some((line) =>
                !sent.has(line.bookingItemId) ||
                line.returnedQuantity + line.lostQuantity >
                  sent.get(line.bookingItemId) - (used.get(line.bookingItemId) ?? 0))) {
            output.push({ id: change.id, status: 'conflict', version: serverVersion,
              serverRecord: previous?.payload ?? null });
            continue;
          }
          const inserted = await client.query(`INSERT INTO return_records
            (id,shop_id,booking_id,staff_id,staff_name,returned_at,notes)
            VALUES ($1,$2,$3,$4,$5,$6,$7) ON CONFLICT (id) DO NOTHING RETURNING id`,
          [change.id, req.shopId, d.bookingId, req.staff.id,
            req.staff.name ?? d.staffName, d.returnedAt, d.notes]);
          if (!inserted.rowCount) {
            output.push({ id: change.id, status: 'conflict', version: 0,
              serverRecord: null });
            continue;
          }
          for (const line of d.lines) {
            await client.query(`INSERT INTO return_lines
              (id,shop_id,booking_id,return_record_id,booking_item_id,
               returned_quantity,damaged_quantity,lost_quantity,
               charge_override_rupees,charge_waived)
              VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
            [line.id, req.shopId, d.bookingId, change.id, line.bookingItemId,
              line.returnedQuantity, line.damagedQuantity, line.lostQuantity,
              line.chargeOverrideRupees, line.chargeWaived]);
            used.set(line.bookingItemId, (used.get(line.bookingItemId) ?? 0) +
              line.returnedQuantity + line.lostQuantity);
          }
          if ([...sent].every(([id, quantity]) => used.get(id) === quantity)) {
            await client.query(`UPDATE bookings SET status='returned', updated_at=now()
              WHERE shop_id=$1 AND id=$2`, [req.shopId, d.bookingId]);
          }
          const recorded = await client.query(
            'SELECT record_return_sync_change($1,$2) AS version',
            [req.shopId, change.id]);
          output.push({ id: change.id, status: 'applied',
            version: Number(recorded.rows[0].version) });
          continue;
        }
        if (change.operation === 'delete') {
          if (row) await client.query(`UPDATE ${table} SET deleted_at = now(), updated_at = now()
            WHERE shop_id = $1 AND id = $2`, [req.shopId, change.id]);
        } else if (change.entityType === 'booking') {
          const d = change.data;
          const values = [req.shopId, change.id, d.customerId, d.venue, d.eventType,
            d.eventStartDate, d.eventEndDate, d.deliveryAt, d.expectedReturnAt,
            d.status, d.cancellationReason, d.notes];
          if (row) {
            await client.query(`UPDATE bookings SET customer_id=$3, venue=$4,
              event_type=$5, event_start_date=$6, event_end_date=$7,
              delivery_at=$8, expected_return_at=$9, status=$10,
              cancellation_reason=$11, notes=$12, updated_at=now()
              WHERE shop_id=$1 AND id=$2`, values);
          } else {
            const inserted = await client.query(`INSERT INTO bookings
              (shop_id,id,customer_id,venue,event_type,event_start_date,
               event_end_date,delivery_at,expected_return_at,status,
               cancellation_reason,notes)
              VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
              ON CONFLICT (id) DO NOTHING RETURNING id`, values);
            if (!inserted.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: 0,
                serverRecord: null });
              continue;
            }
          }
        } else if (change.entityType === 'booking_item') {
          const d = change.data;
          const values = [req.shopId, change.id, d.bookingId, d.itemId, d.oneOffName,
            d.oneOffImagePath, d.unit, d.quantity, d.rateRupees,
            d.lossChargeRupees, d.pricingMode];
          if (row) {
            await client.query(`UPDATE booking_items SET item_id=$4, one_off_name=$5,
              one_off_image_path=$6, unit=$7, quantity=$8, rate_rupees=$9,
              loss_charge_rupees=$10, pricing_mode=$11, deleted_at=NULL,
              updated_at=now() WHERE shop_id=$1 AND id=$2 AND booking_id=$3`, values);
          } else {
            const inserted = await client.query(`INSERT INTO booking_items
              (shop_id,id,booking_id,item_id,one_off_name,one_off_image_path,
               unit,quantity,rate_rupees,loss_charge_rupees,pricing_mode)
              VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
              ON CONFLICT (id) DO NOTHING RETURNING id`, values);
            if (!inserted.rowCount) {
              output.push({ id: change.id, status: 'conflict', version: 0,
                serverRecord: null });
              continue;
            }
          }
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
    if (results.forbidden) return res.status(403).json({ error: 'not_assigned' });
    await pool.query(`UPDATE devices SET last_sync_at = now()
      WHERE shop_id = $1 AND device_id_hash = $2 AND unbound_at IS NULL AND deleted_at IS NULL`,
    [req.shopId, req.deviceHash]);
    res.json({ results });
  });
  return router;
}

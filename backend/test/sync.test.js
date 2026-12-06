import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import test from 'node:test';
import { Pool } from 'pg';
import { hashPassword } from '../src/password.js';
import { migrate } from '../src/migrate.js';
import { createServer } from '../src/service.js';

test('sync replays tenant changes, rejects stale writes, and keeps tombstones',
  { skip: !process.env.TEST_DATABASE_URL }, async () => {
    const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL });
    let server;
    try {
      await migrate(pool);
      const email = `${randomUUID()}@example.test`;
      const password = 'phase seven test password';
      await pool.query("INSERT INTO admin_users (email, password_hash, role) VALUES ($1, $2, 'super_admin')",
        [email, await hashPassword(password)]);
      server = createServer({ pool, config: { secret: 'test-access-secret-with-more-than-32-bytes', allowedOrigins: [] } }).listen(0);
      const base = `http://127.0.0.1:${server.address().port}`;
      const request = async (path, method = 'GET', body, headers = {}) => {
        const response = await fetch(`${base}${path}`, { method,
          headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...headers },
          body: body ? JSON.stringify(body) : undefined });
        return { status: response.status,
          body: response.status === 204 ? null : await response.json() };
      };
      const login = await request('/v1/admin/auth/login', 'POST', { email, password });
      const admin = { authorization: `Bearer ${login.body.accessToken}` };
      const shop = async (name) => (await request('/v1/admin/shops', 'POST',
        { shopName: name, ownerName: 'Owner', phone: '9876543210' }, admin)).body.shop.id;
      const shopA = await shop('Sync A');
      const shopB = await shop('Sync B');
      const keyFor = async (id) => (await request(`/v1/admin/shops/${id}/licenses`, 'POST',
        { licenseType: 'lifetime', startsAt: new Date(Date.now() - 86400000).toISOString(),
          expiresAt: null, graceDays: 7 }, admin)).body.licenseKey;
      const keyA = await keyFor(shopA);
      const keyB = await keyFor(shopB);
      const deviceA = 'sync-device-a';
      const deviceB = 'sync-device-b';
      for (const [key, device] of [[keyA, deviceA], [keyB, deviceB]]) {
        assert.equal((await request('/v1/licenses/activate', 'POST',
          { licenseKey: key, phone: '9876543210', deviceId: device, platform: 'android' })).body.valid, true);
      }
      const authA = { authorization: `License ${keyA}`, 'x-device-id': deviceA };
      const authB = { authorization: `License ${keyB}`, 'x-device-id': deviceB };
      assert.equal((await request('/v1/app/profile/logo', 'PATCH',
        { logoData: 'data:image/png;base64,AA==' }, authA)).status, 400);
      const tinyPng = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScL/nwAAAABJRU5ErkJggg==';
      const logo = await request('/v1/app/profile/logo', 'PATCH',
        { logoData: tinyPng }, authA);
      assert.equal(logo.status, 200);
      assert.equal(logo.body.profile.logoPath, tinyPng);
      const initial = await request('/v1/sync/pull?cursor=0&limit=1', 'GET', undefined, authA);
      assert.equal(initial.status, 200);
      assert.equal(initial.body.changes[0].entityType, 'shop');
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined, authA)).body.changes
        .some((row) => row.data.logoPath === tinyPng), true);
      const id = randomUUID();
      const first = { entityType: 'customer', id, baseVersion: 0,
        operation: 'upsert', data: { name: 'Asha', phone: null, address: null } };
      const created = await request('/v1/sync/push', 'POST', { changes: [first] }, authA);
      assert.equal(created.status, 200);
      assert.equal(created.body.results[0].status, 'applied');
      const v1 = created.body.results[0].version;
      assert.ok(v1 > initial.body.nextCursor);
      const again = await request('/v1/sync/push', 'POST', { changes: [first] }, authA);
      assert.equal(again.body.results[0].version, v1);
      const edited = await request('/v1/sync/push', 'POST', { changes: [
        { ...first, baseVersion: v1, data: { name: 'Asha Edited', phone: null, address: null } },
      ] }, authA);
      const v2 = edited.body.results[0].version;
      assert.ok(v2 > v1);
      const conflict = await request('/v1/sync/push', 'POST', { changes: [
        { ...first, baseVersion: v1, data: { name: 'Stale', phone: null, address: null } },
      ] }, authA);
      assert.equal(conflict.body.results[0].status, 'conflict');
      assert.equal(conflict.body.results[0].serverRecord.name, 'Asha Edited');
      const pull = await request(`/v1/sync/pull?cursor=${initial.body.nextCursor}`, 'GET', undefined, authA);
      assert.deepEqual(pull.body.changes.filter((row) => row.id === id).map((row) => row.version), [v1, v2]);
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined, authB)).body.changes
        .some((row) => row.id === id), false);
      const foreignId = await request('/v1/sync/push', 'POST', { changes: [first] }, authB);
      assert.equal(foreignId.status, 200);
      assert.equal(foreignId.body.results[0].status, 'conflict');
      assert.equal(foreignId.body.results[0].serverRecord, null);
      const removed = await request('/v1/sync/push', 'POST', { changes: [
        { entityType: 'customer', id, baseVersion: v2, operation: 'delete' },
      ] }, authA);
      assert.equal(removed.body.results[0].status, 'applied');
      const tombstone = await request(`/v1/sync/pull?cursor=${v2}`, 'GET', undefined, authA);
      assert.ok(tombstone.body.changes[0].data.deletedAt);
      const catalog = await pool.query('SELECT count(*)::int AS count FROM master_items WHERE deleted_at IS NULL');
      assert.ok(catalog.rows[0].count >= 40);
      const itemId = randomUUID();
      const item = { entityType: 'item', id: itemId, baseVersion: 0,
        operation: 'upsert', data: { masterItemId: '00000000-0000-4000-8000-000000000001',
          name: 'Plastic chair', unit: 'piece', stockQuantity: 600,
          pricingMode: 'per_event', rateRupees: 12, lossChargeRupees: 100,
          imagePath: 'assets/catalog/seating.png', isActive: true } };
      const itemCreated = await request('/v1/sync/push', 'POST', { changes: [item] }, authA);
      assert.equal(itemCreated.status, 200);
      assert.equal(itemCreated.body.results[0].status, 'applied');
      const itemVersion = itemCreated.body.results[0].version;
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [item] }, authA))
        .body.results[0].version, itemVersion);
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined, authB))
        .body.changes.some((row) => row.id === itemId), false);
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [item] }, authB))
        .body.results[0].status, 'conflict');
      const changedItem = await request('/v1/sync/push', 'POST', { changes: [
        { ...item, baseVersion: itemVersion, data: { ...item.data,
          stockQuantity: 550, isActive: false } },
      ] }, authA);
      assert.equal(changedItem.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [item] }, authA))
        .body.results[0].status, 'conflict');
      const itemChange = (await request(`/v1/sync/pull?cursor=${itemVersion}`, 'GET', undefined, authA))
        .body.changes.find((row) => row.id === itemId);
      assert.equal(itemChange.data.stockQuantity, 550);
      assert.equal(itemChange.data.isActive, false);
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [
        { ...item, id: randomUUID(), data: { ...item.data, stockQuantity: -1 } },
      ] }, authA)).status, 400);
      const bookingCustomerId = randomUUID();
      const bookingCustomer = { entityType: 'customer', id: bookingCustomerId,
        baseVersion: 0, operation: 'upsert',
        data: { name: 'Meera', phone: '9876543210', address: 'Village' } };
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [bookingCustomer] }, authA)).body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...item, baseVersion: changedItem.body.results[0].version,
        data: { ...item.data, stockQuantity: 550, isActive: true },
      }] }, authA)).body.results[0].status, 'applied');
      const bookingId = randomUUID();
      const booking = { entityType: 'booking', id: bookingId,
        baseVersion: 0, operation: 'upsert', data: {
          customerId: bookingCustomerId, venue: 'Village hall', eventType: 'wedding',
          eventStartDate: '2027-01-10', eventEndDate: '2027-01-12',
          deliveryAt: '2027-01-09T10:00:00.000Z',
          expectedReturnAt: '2027-01-13T10:00:00.000Z',
          status: 'draft', cancellationReason: null, notes: null,
        } };
      const bookingCreated = await request('/v1/sync/push', 'POST',
        { changes: [booking] }, authA);
      assert.equal(bookingCreated.body.results[0].status, 'applied');
      const bookingVersion = bookingCreated.body.results[0].version;
      const bookingLineId = randomUUID();
      const bookingLine = { entityType: 'booking_item', id: bookingLineId,
        baseVersion: 0, operation: 'upsert', data: {
          bookingId, itemId, oneOffName: null, oneOffImagePath: null,
          unit: 'piece', quantity: 5, rateRupees: 12,
          lossChargeRupees: 100, pricingMode: 'per_event',
        } };
      const lineCreated = await request('/v1/sync/push', 'POST',
        { changes: [bookingLine] }, authA);
      assert.equal(lineCreated.body.results[0].status, 'applied');
      const lineVersion = lineCreated.body.results[0].version;
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [bookingLine] }, authA)).body.results[0].version, lineVersion);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [bookingLine] }, authB)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...bookingLine, id: randomUUID(), data: { ...bookingLine.data, quantity: 3 },
      }] }, authA)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...bookingLine, id: randomUUID(), data: { ...bookingLine.data,
          itemId: randomUUID() },
      }] }, authA)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...bookingLine, id: randomUUID(), data: { ...bookingLine.data,
          quantity: -1 },
      }] }, authA)).status, 400);
      const lineUpdated = await request('/v1/sync/push', 'POST', { changes: [{
        ...bookingLine, baseVersion: lineVersion,
        data: { ...bookingLine.data, quantity: 7 },
      }] }, authA);
      assert.equal(lineUpdated.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...bookingLine, baseVersion: lineVersion,
        data: { ...bookingLine.data, quantity: 8 },
      }] }, authA)).body.results[0].status, 'conflict');
      const lineFeed = (await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authA)).body.changes.filter((row) => row.id === bookingLineId);
      assert.equal(lineFeed.at(-1).data.quantity, 7);
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authB)).body.changes.some((row) => row.id === bookingLineId), false);
      const lineDeleted = await request('/v1/sync/push', 'POST', { changes: [{
        entityType: 'booking_item', id: bookingLineId,
        baseVersion: lineUpdated.body.results[0].version, operation: 'delete',
      }] }, authA);
      assert.equal(lineDeleted.body.results[0].status, 'applied');
      assert.ok((await request(`/v1/sync/pull?cursor=${lineUpdated.body.results[0].version}`,
        'GET', undefined, authA)).body.changes.find(
        (row) => row.id === bookingLineId).data.deletedAt);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [booking] }, authA)).body.results[0].version, bookingVersion);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [booking] }, authB)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...booking, id: randomUUID(), data: { ...booking.data,
          eventEndDate: '2027-01-09' },
      }] }, authA)).status, 400);
      const confirmed = await request('/v1/sync/push', 'POST', { changes: [{
        ...booking, baseVersion: bookingVersion,
        data: { ...booking.data, status: 'confirmed' },
      }] }, authA);
      assert.equal(confirmed.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...booking, baseVersion: bookingVersion,
        data: { ...booking.data, venue: 'Stale venue' },
      }] }, authA)).body.results[0].status, 'conflict');
      const confirmedVersion = confirmed.body.results[0].version;
      const cancelled = await request('/v1/sync/push', 'POST', { changes: [{
        ...booking, baseVersion: confirmedVersion,
        data: { ...booking.data, status: 'cancelled',
          cancellationReason: 'Event postponed' },
      }] }, authA);
      assert.equal(cancelled.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...booking, baseVersion: cancelled.body.results[0].version,
        data: { ...booking.data, status: 'draft' },
      }] }, authA)).body.results[0].status, 'conflict');
      const bookingFeed = (await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authA)).body.changes.filter((row) => row.id === bookingId);
      assert.equal(bookingFeed.at(-1).data.cancellationReason, 'Event postponed');
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authB)).body.changes.some((row) => row.id === bookingId), false);
      const dispatchBookingId = randomUUID();
      const dispatchLineId = randomUUID();
      const dispatchId = randomUUID();
      const countedId = randomUUID();
      const dispatchBooking = { ...booking, id: dispatchBookingId,
        data: { ...booking.data, status: 'confirmed' } };
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [dispatchBooking] }, authA)).body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...bookingLine, id: dispatchLineId,
        data: { ...bookingLine.data, bookingId: dispatchBookingId, quantity: 5 },
      }] }, authA)).body.results[0].status, 'applied');
      const dispatch = { entityType: 'dispatch', id: dispatchId,
        baseVersion: 0, operation: 'upsert', data: {
          bookingId: dispatchBookingId, staffName: 'Owner',
          customerRepresentative: 'Meera', proofImagePath: tinyPng,
          dispatchedAt: '2027-01-09T11:00:00.000Z',
          lines: [{ id: countedId, bookingItemId: dispatchLineId, quantity: 4 }],
        } };
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...dispatch, id: randomUUID(), data: { ...dispatch.data,
          lines: [{ ...dispatch.data.lines[0], id: randomUUID(), quantity: 6 }] },
      }] }, authA)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...dispatch, id: randomUUID(), data: { ...dispatch.data,
          lines: [{ ...dispatch.data.lines[0], id: randomUUID(),
            bookingItemId: randomUUID() }] },
      }] }, authA)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [dispatch] }, authB)).body.results[0].status, 'conflict');
      const dispatched = await request('/v1/sync/push', 'POST',
        { changes: [dispatch] }, authA);
      assert.equal(dispatched.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [dispatch] }, authA)).body.results[0].version,
      dispatched.body.results[0].version);
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...dispatch, id: randomUUID(), data: { ...dispatch.data,
          lines: [{ ...dispatch.data.lines[0], id: randomUUID() }] },
      }] }, authA)).body.results[0].status, 'conflict');
      const dispatchedRows = (await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authA)).body.changes;
      assert.equal(dispatchedRows.find((row) => row.id === dispatchId).data.lines[0].quantity, 4);
      assert.equal(dispatchedRows.filter((row) => row.id === dispatchBookingId).at(-1).data.status,
        'dispatched');
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authB)).body.changes.some((row) => row.id === dispatchId), false);
      const firstReturn = { entityType: 'return', id: randomUUID(),
        baseVersion: 0, operation: 'upsert', data: {
          bookingId: dispatchBookingId, staffName: 'Owner',
          returnedAt: '2027-01-10T10:00:00.000Z', notes: 'Damaged edge',
          lines: [{ id: randomUUID(), bookingItemId: dispatchLineId,
            returnedQuantity: 2, damagedQuantity: 1, lostQuantity: 0,
            chargeOverrideRupees: 20, chargeWaived: false }],
        } };
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [firstReturn] }, authB)).body.results[0].status, 'conflict');
      const returnedOnce = await request('/v1/sync/push', 'POST',
        { changes: [firstReturn] }, authA);
      assert.equal(returnedOnce.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [firstReturn] }, authA)).body.results[0].version,
      returnedOnce.body.results[0].version);
      const overReturn = { ...firstReturn, id: randomUUID(),
        data: { ...firstReturn.data, lines: [{ ...firstReturn.data.lines[0],
          id: randomUUID(), returnedQuantity: 3, damagedQuantity: 0,
          chargeOverrideRupees: null }] } };
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [overReturn] }, authA)).body.results[0].status, 'conflict');
      const secondReturn = { ...firstReturn, id: randomUUID(),
        data: { ...firstReturn.data, returnedAt: '2027-01-11T10:00:00.000Z',
          notes: 'Waived for customer', lines: [{ ...firstReturn.data.lines[0],
            id: randomUUID(), returnedQuantity: 1, damagedQuantity: 0,
            lostQuantity: 1, chargeOverrideRupees: null, chargeWaived: true }] } };
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [secondReturn] }, authA)).body.results[0].status, 'applied');
      const returnRows = (await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authA)).body.changes;
      assert.equal(returnRows.filter((row) => row.entityType === 'return' &&
        row.data.bookingId === dispatchBookingId).length, 2);
      assert.equal(returnRows.find((row) => row.id === firstReturn.id).data
        .lines[0].chargeOverrideRupees, 20);
      assert.equal(returnRows.filter((row) => row.id === dispatchBookingId).at(-1)
        .data.status, 'returned');
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authB)).body.changes.some((row) => row.id === firstReturn.id), false);
      const finance = { entityType: 'booking_finance', id: dispatchBookingId,
        baseVersion: 0, operation: 'upsert', data: {
          extraChargesRupees: 100, discountRupees: 20,
          gstEnabled: true, gstBasisPoints: 1800, dueDate: '2027-01-20',
        } };
      const financeSaved = await request('/v1/sync/push', 'POST',
        { changes: [finance] }, authA);
      assert.equal(financeSaved.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [finance] }, authA)).body.results[0].version,
      financeSaved.body.results[0].version);
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...finance, data: { ...finance.data, discountRupees: -1 },
      }] }, authA)).status, 400);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [finance] }, authB)).body.results[0].status, 'conflict');
      const payment = { entityType: 'payment', id: randomUUID(),
        baseVersion: 0, operation: 'upsert', data: {
          bookingId: dispatchBookingId, kind: 'advance', amountRupees: 200,
          mode: 'upi', paidAt: '2027-01-09T12:00:00.000Z', note: null,
        } };
      const paymentSaved = await request('/v1/sync/push', 'POST',
        { changes: [payment] }, authA);
      assert.equal(paymentSaved.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [payment] }, authA)).body.results[0].version,
      paymentSaved.body.results[0].version);
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...payment, id: randomUUID(), data: { ...payment.data,
          bookingId: bookingId },
      }] }, authA)).body.results[0].status, 'conflict');
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...payment, id: randomUUID(), data: { ...payment.data,
          amountRupees: -1 },
      }] }, authA)).status, 400);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [payment] }, authB)).body.results[0].status, 'conflict');
      const invoice = { entityType: 'invoice', id: randomUUID(),
        baseVersion: 0, operation: 'upsert', data: {
          bookingId: dispatchBookingId,
          invoiceNumber: 'TB-2027-ABCDEF012345',
          issuedAt: '2027-01-12T09:00:00.000Z',
          snapshot: { shopName: 'Test Tent House',
            lines: [{ name: 'Hire', quantity: 1, rateRupees: 774,
              days: 1, amountRupees: 774 }],
            itemsRupees: 774, extraChargesRupees: 0, discountRupees: 0,
            lossRupees: 0, taxRupees: 0, gstEnabled: false,
            gstBasisPoints: 0, payments: [{ amountRupees: 200 }] },
          grandTotalRupees: 774, paidRupees: 200, dueRupees: 574,
        } };
      const issued = await request('/v1/sync/push', 'POST',
        { changes: [invoice] }, authA);
      assert.equal(issued.body.results[0].status, 'applied');
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [invoice] }, authA)).body.results[0].version,
      issued.body.results[0].version);
      assert.equal((await request('/v1/sync/push', 'POST', { changes: [{
        ...invoice, id: randomUUID(), data: { ...invoice.data,
          dueRupees: 575 },
      }] }, authA)).status, 400);
      assert.equal((await request('/v1/sync/push', 'POST',
        { changes: [invoice] }, authB)).body.results[0].status, 'conflict');
      const financeRows = (await request('/v1/sync/pull?cursor=0', 'GET',
        undefined, authA)).body.changes;
      assert.equal(financeRows.filter((r) => r.id === dispatchBookingId).at(-1)
        .data.extraChargesRupees, 100);
      assert.equal(financeRows.find((r) => r.id === payment.id).data.amountRupees, 200);
      assert.equal(financeRows.find((r) => r.id === invoice.id).data.dueRupees, 574);
      const license = (await request(`/v1/admin/shops/${shopA}/licenses`, 'GET', undefined, admin)).body.licenses[0];
      assert.equal((await request(`/v1/admin/shops/${shopA}/licenses/${license.id}/devices/${license.devices[0].id}/unbind`,
        'POST', undefined, admin)).status, 204);
      const replacement = 'sync-replacement-device';
      assert.equal((await request('/v1/licenses/activate', 'POST',
        { licenseKey: keyA, phone: '9876543210', deviceId: replacement, platform: 'android' })).body.valid, true);
      const replacementPull = await request('/v1/sync/pull?cursor=0', 'GET', undefined,
        { authorization: `License ${keyA}`, 'x-device-id': replacement });
      assert.equal(replacementPull.body.changes.filter((row) => row.id === id).at(-1).data.deletedAt != null, true);
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined, authA)).status, 403);
      assert.equal((await request('/v1/sync/pull?cursor=0', 'GET', undefined,
        { authorization: `License ${keyA}`, 'x-device-id': 'wrong-device' })).status, 403);
    } finally {
      if (server) await new Promise((resolve) => server.close(resolve));
      await pool.end();
    }
  });

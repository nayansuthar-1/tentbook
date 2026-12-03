import { Pool } from 'pg';

export function createPool(connectionString = process.env.DATABASE_URL) {
  if (!connectionString) throw new Error('DATABASE_URL is required');
  return new Pool({ connectionString, max: 10 });
}

// Every tenant query runs with RLS active in an unprivileged role. The role
// and setting are transaction-local, so pooled connections cannot leak scope.
export async function withShop(pool, shopId, action) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SET LOCAL ROLE tentbook_api');
    await client.query("SELECT set_config('tentbook.shop_id', $1, true)", [shopId]);
    const result = await action(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

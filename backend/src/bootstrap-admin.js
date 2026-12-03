import { createPool } from './db.js';
import { hashPassword } from './password.js';

const email = process.env.ADMIN_EMAIL?.trim().toLowerCase();
const password = process.env.ADMIN_PASSWORD;
if (!email || !password || password.length < 12) throw new Error('ADMIN_EMAIL and ADMIN_PASSWORD (12+ characters) are required');
const pool = createPool();
try {
  const hash = await hashPassword(password);
  await pool.query(
    `INSERT INTO admin_users (email, password_hash, role) VALUES ($1, $2, 'super_admin')
     ON CONFLICT (email) DO UPDATE SET password_hash = excluded.password_hash,
       is_active = true, updated_at = now()`,
    [email, hash],
  );
  console.log(`Admin ready: ${email}`);
} finally { await pool.end(); }

import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { rateLimit } from 'express-rate-limit';
import jwt from 'jsonwebtoken';
import { createHash, randomBytes } from 'node:crypto';
import { z, ZodError } from 'zod';
import { createPool, withShop } from './db.js';
import { hashPassword, verifyPassword } from './password.js';

const loginInput = z.object({ email: z.email().max(254), password: z.string().min(1).max(1024) }).strict();
const refreshInput = z.object({ refreshToken: z.string().regex(/^[a-f0-9]{64}$/) }).strict();
const shopInput = z.object({
  shopName: z.string().trim().min(1).max(160),
  ownerName: z.string().trim().min(1).max(160),
  phone: z.string().trim().regex(/^\+?[0-9 -]{7,20}$/).refine((value) => {
    const digits = value.replace(/\D/g, '');
    return digits.length >= 7 && digits.length <= 15;
  }),
  address: z.string().trim().max(500).optional(),
  town: z.string().trim().max(120).optional(),
  district: z.string().trim().max(120).optional(),
}).strict();
const idInput = z.uuid();
const tokenHash = (value) => createHash('sha256').update(value).digest('hex');

function configFromEnv() {
  const secret = process.env.JWT_ACCESS_SECRET;
  if (!secret || Buffer.byteLength(secret) < 32) throw new Error('JWT_ACCESS_SECRET must be at least 32 bytes');
  return { secret, allowedOrigins: (process.env.ALLOWED_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean) };
}

function accessToken(admin, secret) {
  return jwt.sign({ role: admin.role, scope: 'admin' }, secret, {
    subject: admin.id, issuer: 'tentbook-api', audience: 'tentbook-admin', expiresIn: '15m', algorithm: 'HS256',
  });
}

async function issueRefresh(client, adminId) {
  const token = randomBytes(32).toString('hex');
  await client.query(
    "INSERT INTO admin_refresh_sessions (admin_user_id, token_hash, expires_at) VALUES ($1, $2, now() + interval '30 days')",
    [adminId, tokenHash(token)],
  );
  return token;
}

function publicAdmin(row) { return { id: row.id, email: row.email, role: row.role }; }
function publicShop(row) {
  return { id: row.id, shopName: row.shop_name, ownerName: row.owner_name, phone: row.phone,
    address: row.address, town: row.town, district: row.district, createdAt: row.created_at };
}

export function createServer({ pool = createPool(), config = configFromEnv() } = {}) {
  const app = express();
  app.disable('x-powered-by');
  app.use(helmet());
  app.use(cors({ origin: (origin, callback) => callback(null, !origin || config.allowedOrigins.includes(origin)) }));
  app.use(express.json({ limit: '32kb' }));

  const authLimit = rateLimit({ windowMs: 15 * 60 * 1000, limit: 20, standardHeaders: 'draft-8', legacyHeaders: false });
  app.get('/health', (_req, res) => res.json({ status: 'ok' }));

  async function requireAdmin(req, res, next) {
    try {
      const match = /^Bearer (\S+)$/.exec(req.get('authorization') ?? '');
      if (!match) return res.status(401).json({ error: 'unauthorized' });
      const claims = jwt.verify(match[1], config.secret, {
        issuer: 'tentbook-api', audience: 'tentbook-admin', algorithms: ['HS256'],
      });
      if (claims.scope !== 'admin' || !idInput.safeParse(claims.sub).success) return res.status(401).json({ error: 'unauthorized' });
      const result = await pool.query(
        'SELECT id, email, role FROM admin_users WHERE id = $1 AND is_active = true AND deleted_at IS NULL', [claims.sub],
      );
      if (!result.rowCount) return res.status(401).json({ error: 'unauthorized' });
      req.admin = result.rows[0];
      next();
    } catch (error) {
      if (error instanceof jwt.JsonWebTokenError || error instanceof jwt.TokenExpiredError) return res.status(401).json({ error: 'unauthorized' });
      next(error);
    }
  }

  app.post('/v1/admin/auth/login', authLimit, async (req, res) => {
    const { email, password } = loginInput.parse(req.body);
    const result = await pool.query(
      'SELECT id, email, role, password_hash FROM admin_users WHERE lower(email) = $1 AND is_active = true AND deleted_at IS NULL',
      [email.toLowerCase()],
    );
    const admin = result.rows[0];
    if (!admin) {
      await hashPassword(password); // keep missing-account timing near bad-password timing
      return res.status(401).json({ error: 'invalid_credentials' });
    }
    if (!(await verifyPassword(password, admin.password_hash))) return res.status(401).json({ error: 'invalid_credentials' });
    const client = await pool.connect();
    let refreshToken;
    try {
      await client.query('BEGIN');
      refreshToken = await issueRefresh(client, admin.id);
      await client.query(
        `INSERT INTO admin_audit_logs (admin_user_id, action, target_type, target_id)
         VALUES ($1, 'admin.login', 'admin_user', $1)`, [admin.id],
      );
      await client.query('COMMIT');
    } catch (error) { await client.query('ROLLBACK'); throw error; }
    finally { client.release(); }
    res.json({ accessToken: accessToken(admin, config.secret), refreshToken, admin: publicAdmin(admin) });
  });

  app.post('/v1/admin/auth/refresh', authLimit, async (req, res) => {
    const { refreshToken } = refreshInput.parse(req.body);
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const result = await client.query(
        `SELECT s.id AS session_id, a.id, a.email, a.role FROM admin_refresh_sessions s
         JOIN admin_users a ON a.id = s.admin_user_id
         WHERE s.token_hash = $1 AND s.revoked_at IS NULL AND s.expires_at > now()
           AND a.is_active = true AND a.deleted_at IS NULL FOR UPDATE OF s`, [tokenHash(refreshToken)],
      );
      if (!result.rowCount) {
        await client.query('ROLLBACK');
        return res.status(401).json({ error: 'invalid_refresh_token' });
      }
      const admin = result.rows[0];
      await client.query('UPDATE admin_refresh_sessions SET revoked_at = now() WHERE id = $1', [admin.session_id]);
      const replacement = await issueRefresh(client, admin.id);
      await client.query('COMMIT');
      res.json({ accessToken: accessToken(admin, config.secret), refreshToken: replacement, admin: publicAdmin(admin) });
    } catch (error) { await client.query('ROLLBACK'); throw error; }
    finally { client.release(); }
  });

  app.post('/v1/admin/auth/logout', async (req, res) => {
    const { refreshToken } = refreshInput.parse(req.body);
    await pool.query('UPDATE admin_refresh_sessions SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL', [tokenHash(refreshToken)]);
    res.status(204).end();
  });

  app.get('/v1/admin/me', requireAdmin, (req, res) => res.json({ admin: publicAdmin(req.admin) }));

  app.post('/v1/admin/shops', requireAdmin, async (req, res) => {
    if (req.admin.role !== 'super_admin') return res.status(403).json({ error: 'forbidden' });
    const input = shopInput.parse(req.body);
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const result = await client.query(
        `INSERT INTO shops (shop_name, owner_name, phone, address, town, district)
         VALUES ($1, $2, $3, $4, $5, $6) RETURNING id, shop_name, owner_name, phone, address, town, district, created_at`,
        [input.shopName, input.ownerName, input.phone, input.address ?? null, input.town ?? null, input.district ?? null],
      );
      const shop = result.rows[0];
      await client.query(
        `INSERT INTO admin_audit_logs (admin_user_id, shop_id, action, target_type, target_id, details)
         VALUES ($1, $2, 'shop.create', 'shop', $2, $3)`, [req.admin.id, shop.id, JSON.stringify({ shopName: shop.shop_name })],
      );
      await client.query('COMMIT');
      res.status(201).json({ shop: publicShop(shop) });
    } catch (error) { await client.query('ROLLBACK'); throw error; }
    finally { client.release(); }
  });

  app.get('/v1/admin/shops/:id', requireAdmin, async (req, res) => {
    const id = idInput.parse(req.params.id);
    const result = await pool.query(
      `SELECT id, shop_name, owner_name, phone, address, town, district, created_at
       FROM shops WHERE id = $1 AND deleted_at IS NULL`, [id],
    );
    if (!result.rowCount) return res.status(404).json({ error: 'not_found' });
    res.json({ shop: publicShop(result.rows[0]) });
  });

  // This is the tenant-query foundation for activation and sync phases. The
  // shop ID comes from a verified future app credential, never a request body.
  app.locals.withShop = (shopId, action) => withShop(pool, shopId, action);

  app.use((error, _req, res, _next) => {
    if (error instanceof ZodError) return res.status(400).json({ error: 'validation_error', fields: error.issues.map((issue) => issue.path.join('.')) });
    if (error instanceof SyntaxError && 'body' in error) return res.status(400).json({ error: 'invalid_json' });
    console.error(error);
    res.status(500).json({ error: 'internal_error' });
  });
  return app;
}

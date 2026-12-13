-- Schema khởi tạo đầy đủ cho Cloudflare D1 (DMX275 Multi-Tenant Web Satellite)
-- Mỗi tài khoản App DMX-V2 được cấp quyền dùng Web sở hữu 1 cụm độc lập theo tenant_id (mặc định dữ liệu cũ thuộc 'dung').
-- Hỗ trợ 5 vai trò: admin, manager (Quản trị viên), user (Nhân viên), pg_manager (Quản lý PG), guest (Khách / PG).

CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  username TEXT NOT NULL COLLATE NOCASE,
  display_name TEXT NOT NULL DEFAULT '',
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('admin', 'manager', 'user', 'guest')),
  account_type TEXT NOT NULL DEFAULT '',
  can_post INTEGER NOT NULL DEFAULT 1,
  is_active INTEGER NOT NULL DEFAULT 1,
  token_version INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  UNIQUE(tenant_id, username)
);

CREATE TABLE IF NOT EXISTS login_attempts (
  key TEXT PRIMARY KEY,
  fail_count INTEGER NOT NULL DEFAULT 0,
  window_start INTEGER NOT NULL,
  locked_until INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS app_settings (
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  key TEXT NOT NULL,
  value TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (tenant_id, key)
);

CREATE TABLE IF NOT EXISTS posts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Chung',
  author_id INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS post_images (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  post_id INTEGER NOT NULL,
  r2_key TEXT NOT NULL UNIQUE,
  filename TEXT NOT NULL DEFAULT '',
  content_type TEXT NOT NULL DEFAULT 'image/webp',
  size_bytes INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS staff_schedules (
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  week_key TEXT NOT NULL,
  week_label TEXT NOT NULL,
  has_dates INTEGER NOT NULL DEFAULT 1,
  day_headers_json TEXT NOT NULL,
  rows_json TEXT NOT NULL,
  raw_tsv TEXT NOT NULL DEFAULT '',
  updated_by INTEGER,
  updated_by_name TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (tenant_id, week_key)
);

CREATE TABLE IF NOT EXISTS pg_staff (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  name TEXT NOT NULL COLLATE NOCASE,
  department TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  updated_at INTEGER NOT NULL,
  UNIQUE(tenant_id, name)
);

CREATE TABLE IF NOT EXISTS pg_week_shifts (
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  week_key TEXT NOT NULL,
  staff_name TEXT NOT NULL COLLATE NOCASE,
  department TEXT NOT NULL DEFAULT '',
  shifts_json TEXT NOT NULL,
  updated_by INTEGER,
  updated_by_name TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (tenant_id, week_key, staff_name)
);

CREATE TABLE IF NOT EXISTS checkins (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  user_id INTEGER,
  nhom TEXT NOT NULL DEFAULT 'PG' CHECK (nhom IN ('PG', 'NV')),
  ho_ten TEXT NOT NULL,
  bo_phan TEXT NOT NULL DEFAULT '',
  tuyen TEXT NOT NULL DEFAULT '',
  dia_diem TEXT NOT NULL DEFAULT '',
  ghi_chu TEXT NOT NULL DEFAULT '',
  lat REAL,
  lng REAL,
  accuracy REAL DEFAULT 0,
  link_maps TEXT NOT NULL DEFAULT '',
  r2_key TEXT NOT NULL DEFAULT '',
  photo_size_bytes INTEGER NOT NULL DEFAULT 0,
  sync_drive_url TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS flyer_assignments (
  tenant_id TEXT PRIMARY KEY,
  payload_json TEXT NOT NULL DEFAULT '{}',
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS map_workspace_state (
  tenant_id TEXT PRIMARY KEY,
  payload_json TEXT NOT NULL DEFAULT '{}',
  updated_by INTEGER,
  updated_by_name TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS coupons (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  category TEXT NOT NULL,
  coupon_date TEXT NOT NULL,
  model TEXT NOT NULL,
  code TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'available' CHECK (status IN ('available', 'claimed')),
  claimed_by INTEGER,
  claimed_by_name TEXT,
  claimed_at INTEGER,
  created_at INTEGER NOT NULL,
  UNIQUE(tenant_id, code),
  FOREIGN KEY (claimed_by) REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS order_requests (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  order_code TEXT NOT NULL,
  order_type TEXT NOT NULL DEFAULT '',
  note TEXT NOT NULL DEFAULT '',
  image_r2_key TEXT NOT NULL DEFAULT '',
  image_size_bytes INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'done')),
  created_by INTEGER NOT NULL,
  created_by_username TEXT NOT NULL DEFAULT '',
  created_by_name TEXT NOT NULL DEFAULT '',
  assignee_id INTEGER NOT NULL,
  assignee_username TEXT NOT NULL DEFAULT '',
  assignee_name TEXT NOT NULL DEFAULT '',
  handler_note TEXT NOT NULL DEFAULT '',
  handled_by INTEGER,
  handled_by_name TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  handled_at INTEGER,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (assignee_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS push_subscriptions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL,
  endpoint TEXT NOT NULL UNIQUE,
  p256dh TEXT NOT NULL,
  auth TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_users_tenant_username ON users(tenant_id, username);
CREATE INDEX IF NOT EXISTS idx_posts_tenant_created ON posts(tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_posts_tenant_category ON posts(tenant_id, category);
CREATE INDEX IF NOT EXISTS idx_post_images_post_id ON post_images(post_id);
CREATE INDEX IF NOT EXISTS idx_post_images_created_at ON post_images(created_at ASC, id ASC);
CREATE INDEX IF NOT EXISTS idx_staff_schedules_tenant_updated ON staff_schedules(tenant_id, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_pg_staff_tenant_order ON pg_staff(tenant_id, sort_order ASC, id ASC);
CREATE INDEX IF NOT EXISTS idx_pg_week_shifts_tenant_week ON pg_week_shifts(tenant_id, week_key);
CREATE INDEX IF NOT EXISTS idx_checkins_tenant_created ON checkins(tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_checkins_tenant_nhom ON checkins(tenant_id, nhom, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_coupons_tenant_lookup ON coupons(tenant_id, status, category, coupon_date, model);
CREATE INDEX IF NOT EXISTS idx_orders_tenant_created ON order_requests(tenant_id, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_orders_tenant_assignee ON order_requests(tenant_id, assignee_id, status, created_at DESC);

CREATE TABLE IF NOT EXISTS dmx_product_catalog (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL DEFAULT '',
  name TEXT NOT NULL,
  search_norm TEXT NOT NULL,
  price INTEGER NOT NULL DEFAULT 0,
  old_price INTEGER NOT NULL DEFAULT 0,
  promo TEXT NOT NULL DEFAULT '',
  image_url TEXT NOT NULL DEFAULT '',
  url TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS dmx_catalog_sync_state (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  status TEXT NOT NULL DEFAULT 'idle',
  message TEXT NOT NULL DEFAULT '',
  updated_at INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_dmx_catalog_norm ON dmx_product_catalog(search_norm);
CREATE INDEX IF NOT EXISTS idx_dmx_catalog_cat ON dmx_product_catalog(category_id);

-- ============================================================================
-- UNIFIED CLOUDFLARE D1 SCHEMA FOR DMX-V2 (App iOS + LINE Bot + Web 275 Hub)
-- Database Name: dmx-v2-db (GỘP CHUNG 1 D1 DUY NHẤT, KHÔNG XUNG ĐỘT TÊN BẢNG)
--
-- LƯU Ý KIẾN TRÚC R2 (GIỮ RIÊNG 2 BUCKET ĐỂ TRÁNH BỘ DỌN 2GB XÓA NHẦM ẢNH):
--   1. Worker (R2_IMAGES -> dmx-anh-bao-cao): chỉ lưu ảnh JPEG báo cáo Bot tự dọn ngắn hạn.
--   2. Pages Web 275 (BUCKET -> portal-images): lưu ảnh bài viết, đơn hàng & Check-in PG (trần 2GB riêng).
-- ============================================================================

PRAGMA foreign_keys = ON;

-- ============================================================================
-- PHẦN A: CÁC BẢNG HỆ SINH THÁI TRUNG TÂM DMX-V2 (TIỀN TỐ dmx_*)
-- ============================================================================

-- 1. Tài khoản Chủ siêu thị / Quản trị hệ thống DMX (PBKDF2-SHA256 100k + JWT HS256 + token_version)
CREATE TABLE IF NOT EXISTS dmx_users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE COLLATE NOCASE,
  email TEXT NOT NULL DEFAULT '',
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  la_admin INTEGER NOT NULL DEFAULT 0,
  cho_dung_bot INTEGER NOT NULL DEFAULT 0,
  cho_xem_thi_dua_tinh INTEGER NOT NULL DEFAULT 0,
  cho_xem_don_hang_xa INTEGER NOT NULL DEFAULT 0,
  cho_chot_tuyen_to_roi INTEGER NOT NULL DEFAULT 0,
  cho_dung_web INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  token_version INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  last_sign_in_at TEXT NOT NULL DEFAULT ''
);
CREATE INDEX IF NOT EXISTS idx_dmx_users_username ON dmx_users(username);

-- 2. Chống brute-force đăng nhập App/Worker (5 lần sai -> khóa 15 phút)
CREATE TABLE IF NOT EXISTS dmx_login_attempts (
  key TEXT PRIMARY KEY,
  fail_count INTEGER NOT NULL DEFAULT 0,
  window_start INTEGER NOT NULL,
  locked_until INTEGER NOT NULL DEFAULT 0
);

-- 3. Hồ sơ người dùng & siêu thị đang chọn
CREATE TABLE IF NOT EXISTS dmx_ho_so (
  nguoi_dung_id TEXT PRIMARY KEY,
  ten_dang_nhap TEXT NOT NULL DEFAULT '',
  cai_dat TEXT NOT NULL DEFAULT '{}',
  sieu_thi_dang_chon TEXT,
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_ho_so_username ON dmx_ho_so(ten_dang_nhap);

-- 4. Danh sách siêu thị theo tài khoản
CREATE TABLE IF NOT EXISTS dmx_sieu_thi (
  id TEXT PRIMARY KEY,
  nguoi_dung_id TEXT NOT NULL,
  ma_sieu_thi TEXT NOT NULL,
  ten_sieu_thi TEXT NOT NULL,
  cai_dat TEXT NOT NULL DEFAULT '{}',
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_sieu_thi_user ON dmx_sieu_thi(nguoi_dung_id, ngay_tao);
CREATE INDEX IF NOT EXISTS idx_dmx_sieu_thi_updated ON dmx_sieu_thi(ngay_cap_nhat DESC);

-- 5. Dữ liệu kinh doanh từng ngày theo tài khoản & siêu thị (có data_version chống ghi đè chéo App <-> Web)
CREATE TABLE IF NOT EXISTS dmx_du_lieu_ngay (
  id TEXT PRIMARY KEY,
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  ngay TEXT NOT NULL,
  du_lieu TEXT NOT NULL DEFAULT '{}',
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL,
  UNIQUE(nguoi_dung_id, sieu_thi_id, ngay)
);

CREATE TABLE IF NOT EXISTS dmx_du_lieu_ngay_ver (
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  ngay TEXT NOT NULL,
  data_version INTEGER NOT NULL DEFAULT 1,
  updated_by TEXT NOT NULL DEFAULT '',
  ngay_cap_nhat TEXT NOT NULL,
  PRIMARY KEY (nguoi_dung_id, sieu_thi_id, ngay)
);
CREATE INDEX IF NOT EXISTS idx_dmx_du_lieu_ngay_lookup ON dmx_du_lieu_ngay(nguoi_dung_id, sieu_thi_id, ngay DESC);
CREATE INDEX IF NOT EXISTS idx_dmx_du_lieu_ngay_latest ON dmx_du_lieu_ngay(nguoi_dung_id, sieu_thi_id, ngay_cap_nhat DESC, ngay DESC);
CREATE INDEX IF NOT EXISTS idx_dmx_du_lieu_ngay_updated ON dmx_du_lieu_ngay(ngay_cap_nhat DESC);

-- 6. Liên kết tài khoản LINE cá nhân <-> tài khoản DMX (Bot OA)
CREATE TABLE IF NOT EXISTS dmx_line_lien_ket (
  line_user_id TEXT PRIMARY KEY,
  nguoi_dung_id TEXT NOT NULL,
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_line_lien_ket_user ON dmx_line_lien_ket(nguoi_dung_id);

-- 7. Mã OTP 6 số liên kết LINE cá nhân (hiệu lực 10 phút)
CREATE TABLE IF NOT EXISTS dmx_line_ma_lien_ket (
  ma_hash TEXT PRIMARY KEY,
  line_user_id TEXT NOT NULL,
  het_han TEXT NOT NULL,
  ngay_tao TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_line_ma_lien_ket_user ON dmx_line_ma_lien_ket(line_user_id);

-- 8. Mã OTP 6 số gắn nhóm LINE (Bot VPS /gannhom hoặc Bot OA /gannhomoa)
CREATE TABLE IF NOT EXISTS dmx_line_ma_gan_nhom (
  ma_hash TEXT PRIMARY KEY,
  nguoi_dung_id TEXT NOT NULL,
  het_han TEXT NOT NULL,
  ngay_tao TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_line_ma_gan_nhom_user ON dmx_line_ma_gan_nhom(nguoi_dung_id);

-- 9. Danh sách nhóm LINE đã gắn theo tài khoản
CREATE TABLE IF NOT EXISTS dmx_line_nhom (
  line_group_id TEXT NOT NULL,
  nguoi_dung_id TEXT NOT NULL,
  ten_nhom TEXT NOT NULL DEFAULT 'Nhóm LINE',
  dang_hoat_dong INTEGER NOT NULL DEFAULT 1,
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL,
  PRIMARY KEY (line_group_id, nguoi_dung_id)
);
CREATE INDEX IF NOT EXISTS idx_dmx_line_nhom_user ON dmx_line_nhom(nguoi_dung_id, ngay_tao);

-- 10. Lịch gửi báo cáo tự động (Bot VPS)
CREATE TABLE IF NOT EXISTS dmx_line_lich_gui (
  id TEXT PRIMARY KEY,
  line_group_id TEXT NOT NULL,
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  gio TEXT NOT NULL,
  cac_thu TEXT NOT NULL DEFAULT '[]',
  cac_noi_dung TEXT NOT NULL DEFAULT '[]',
  kieu_gui TEXT NOT NULL DEFAULT 'anh',
  dang_hoat_dong INTEGER NOT NULL DEFAULT 1,
  lan_gui_cuoi TEXT,
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_line_lich_gui_user ON dmx_line_lich_gui(nguoi_dung_id, sieu_thi_id, gio);
CREATE INDEX IF NOT EXISTS idx_dmx_line_lich_gui_active ON dmx_line_lich_gui(dang_hoat_dong, gio);
CREATE INDEX IF NOT EXISTS idx_dmx_line_lich_gui_group_lookup ON dmx_line_lich_gui(line_group_id, nguoi_dung_id, dang_hoat_dong, ngay_cap_nhat DESC);

-- 11. Metadata ảnh báo cáo trên R2 bucket `dmx-anh-bao-cao`
CREATE TABLE IF NOT EXISTS dmx_line_anh_bao_cao (
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  loai TEXT NOT NULL,
  ngay TEXT NOT NULL,
  nha_cung_cap TEXT NOT NULL DEFAULT 'r2',
  duong_dan_luu_tru TEXT,
  url_ben_ngoai TEXT,
  ngay_cap_nhat TEXT NOT NULL,
  xoa_sau TEXT,
  PRIMARY KEY (nguoi_dung_id, sieu_thi_id, loai)
);
CREATE INDEX IF NOT EXISTS idx_dmx_line_anh_bao_cao_lookup ON dmx_line_anh_bao_cao(nguoi_dung_id, sieu_thi_id, loai, ngay_cap_nhat DESC);

-- 12. Đánh dấu phiên bản ảnh đã gửi lên nhóm LINE trong ngày
CREATE TABLE IF NOT EXISTS dmx_line_anh_da_gui (
  line_group_id TEXT NOT NULL,
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  loai TEXT NOT NULL,
  phien_ban_anh TEXT NOT NULL,
  ngay_gui TEXT NOT NULL,
  PRIMARY KEY (line_group_id, nguoi_dung_id, sieu_thi_id, loai)
);

-- 13. Cấu hình nhắc @tag chưa phản hồi theo nhóm LINE (Bot VPS)
CREATE TABLE IF NOT EXISTS dmx_line_cau_hinh_nhac (
  line_group_id TEXT PRIMARY KEY,
  bat_nhac_phan_hoi INTEGER NOT NULL DEFAULT 0,
  so_phut_cho INTEGER NOT NULL DEFAULT 30,
  ngay_cap_nhat TEXT NOT NULL
);

-- 14. Bộ đếm phiên bản 1 dòng để VPS & Web đồng bộ tức thì
CREATE TABLE IF NOT EXISTS dmx_sync_meta (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  data_ver INTEGER NOT NULL DEFAULT 1,
  sched_ver INTEGER NOT NULL DEFAULT 1,
  updated_at TEXT NOT NULL
);
INSERT OR IGNORE INTO dmx_sync_meta (id, data_ver, sched_ver, updated_at)
VALUES (1, 1, 1, '1970-01-01T00:00:00.000Z');

-- 15. Cấu hình AI tự động trả lời tin nhắn khách hàng Messenger theo từng Fanpage
CREATE TABLE IF NOT EXISTS dmx_fb_messenger_pages (
  page_id TEXT PRIMARY KEY,
  nguoi_dung_id TEXT NOT NULL,
  ten_fanpage TEXT NOT NULL DEFAULT '',
  page_access_token_enc TEXT NOT NULL DEFAULT '',
  token_cuoi TEXT NOT NULL DEFAULT '',
  app_secret_enc TEXT NOT NULL DEFAULT '',
  co_app_secret INTEGER NOT NULL DEFAULT 0,
  verify_token TEXT NOT NULL DEFAULT '',
  bat_ai INTEGER NOT NULL DEFAULT 0,
  ten_sieu_thi TEXT NOT NULL DEFAULT '',
  dia_chi TEXT NOT NULL DEFAULT '',
  gio_mo_cua TEXT NOT NULL DEFAULT '08:00 - 22:00 hàng ngày',
  hotline TEXT NOT NULL DEFAULT '',
  kien_thuc TEXT NOT NULL DEFAULT '',
  giong_dieu TEXT NOT NULL DEFAULT 'thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu',
  phut_tam_dung_khi_nv_tra_loi INTEGER NOT NULL DEFAULT 60,
  bao_tin_line_khi_co_sdt INTEGER NOT NULL DEFAULT 1,
  tong_tin_da_tra_loi INTEGER NOT NULL DEFAULT 0,
  lan_tra_loi_cuoi TEXT NOT NULL DEFAULT '',
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_fb_pages_user ON dmx_fb_messenger_pages(nguoi_dung_id, ngay_cap_nhat DESC);

-- 16. Lịch sử hội thoại ngắn & trạng thái nhân viên tiếp quản cho từng khách Messenger
CREATE TABLE IF NOT EXISTS dmx_fb_messenger_threads (
  page_id TEXT NOT NULL,
  sender_psid TEXT NOT NULL,
  ten_khach TEXT NOT NULL DEFAULT '',
  lich_su_json TEXT NOT NULL DEFAULT '[]',
  tam_dung_den INTEGER NOT NULL DEFAULT 0,
  mid_cuoi TEXT NOT NULL DEFAULT '',
  da_bao_sdt INTEGER NOT NULL DEFAULT 0,
  ngay_cap_nhat TEXT NOT NULL,
  PRIMARY KEY (page_id, sender_psid)
);
CREATE INDEX IF NOT EXISTS idx_dmx_fb_threads_updated ON dmx_fb_messenger_threads(page_id, ngay_cap_nhat DESC);

-- 17. Bản nháp phân tuyến phát tờ rơi chờ người giữ quyền Chốt tuyến xem xét & áp dụng
CREATE TABLE IF NOT EXISTS dmx_flyer_drafts (
  id TEXT PRIMARY KEY,
  tieu_de TEXT NOT NULL DEFAULT '',
  ghi_chu TEXT NOT NULL DEFAULT '',
  so_tuyen INTEGER NOT NULL DEFAULT 0,
  so_buoi INTEGER NOT NULL DEFAULT 0,
  nguoi_gui_id TEXT NOT NULL,
  nguoi_gui_ten TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  trang_thai TEXT NOT NULL DEFAULT 'pending',
  duyet_boi TEXT NOT NULL DEFAULT '',
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_flyer_drafts_created ON dmx_flyer_drafts(ngay_tao DESC);

-- 18. Hàng đợi quét ảnh OCR Gemini nền qua VPS
CREATE TABLE IF NOT EXISTS dmx_scan_jobs (
  id TEXT PRIMARY KEY,
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  ngay TEXT NOT NULL,
  che_do TEXT NOT NULL DEFAULT 'luy_ke',
  so_anh INTEGER NOT NULL DEFAULT 0,
  image_keys_json TEXT NOT NULL DEFAULT '[]',
  api_keys_json TEXT NOT NULL DEFAULT '[]',
  preferred_model TEXT NOT NULL DEFAULT 'auto',
  status TEXT NOT NULL DEFAULT 'pending',
  tom_tat TEXT NOT NULL DEFAULT '',
  ket_qua_json TEXT NOT NULL DEFAULT '',
  loi TEXT NOT NULL DEFAULT '',
  da_xem INTEGER NOT NULL DEFAULT 0,
  ngay_tao TEXT NOT NULL,
  ngay_cap_nhat TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dmx_scan_jobs_status ON dmx_scan_jobs(status, ngay_tao ASC);
CREATE INDEX IF NOT EXISTS idx_dmx_scan_jobs_user_unread ON dmx_scan_jobs(nguoi_dung_id, da_xem, status, ngay_cap_nhat DESC);
CREATE INDEX IF NOT EXISTS idx_dmx_scan_jobs_user_status ON dmx_scan_jobs(nguoi_dung_id, status);

-- ============================================================================
-- PHẦN B: CÁC BẢNG CỔNG WEB 275 ĐA CỤM (GỘP CHUNG VÀO dmx-v2-db)
-- Hỗ trợ 5 vai trò: admin, manager, user (gắn ma_nv), pg_manager, guest (PG).
-- ============================================================================

CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tenant_id TEXT NOT NULL DEFAULT 'dung',
  username TEXT NOT NULL COLLATE NOCASE,
  display_name TEXT NOT NULL DEFAULT '',
  ma_nv TEXT NOT NULL DEFAULT '',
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

CREATE INDEX IF NOT EXISTS idx_users_tenant_username ON users(tenant_id, username);
CREATE INDEX IF NOT EXISTS idx_users_tenant_manv ON users(tenant_id, ma_nv);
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
CREATE INDEX IF NOT EXISTS idx_dmx_catalog_norm ON dmx_product_catalog(search_norm);
CREATE INDEX IF NOT EXISTS idx_dmx_catalog_cat ON dmx_product_catalog(category_id);

-- Lịch sử chống lặp & theo dõi biến động hạng/chuỗi phong độ cho Góc AI Truyền Lửa (dùng chung LINE Bot OA & Web PWA)
CREATE TABLE IF NOT EXISTS dmx_ai_cheer_history (
  ma_nv TEXT PRIMARY KEY,
  state_json TEXT NOT NULL DEFAULT '{}',
  updated_at TEXT NOT NULL
);

-- Nhật ký điểm danh nhân viên tra cứu SK (phục vụ báo cáo 08:30 sáng ngày hôm qua & lệnh /kiemtrask)
CREATE TABLE IF NOT EXISTS dmx_sk_lookup_logs (
  nguoi_dung_id TEXT NOT NULL,
  sieu_thi_id TEXT NOT NULL,
  ngay TEXT NOT NULL,
  ma_nv TEXT NOT NULL,
  ho_ten TEXT NOT NULL DEFAULT '',
  nguon TEXT NOT NULL DEFAULT 'oa',
  so_lan INTEGER NOT NULL DEFAULT 1,
  lan_dau TEXT NOT NULL DEFAULT '',
  lan_cuoi TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (nguoi_dung_id, sieu_thi_id, ngay, ma_nv)
);
CREATE INDEX IF NOT EXISTS idx_dmx_sk_lookup_logs_user_date ON dmx_sk_lookup_logs (nguoi_dung_id, ngay);

-- Hộp thư góp ý hệ thống (dùng chung App & Web; mọi người gửi được, chỉ duongnt xem được)
CREATE TABLE IF NOT EXISTS dmx_gop_y (
  id TEXT PRIMARY KEY,
  nguon TEXT NOT NULL DEFAULT 'app',
  tenant_id TEXT NOT NULL DEFAULT '',
  username TEXT NOT NULL DEFAULT '',
  display_name TEXT NOT NULL DEFAULT '',
  role TEXT NOT NULL DEFAULT '',
  sieu_thi_ten TEXT NOT NULL DEFAULT '',
  noi_dung TEXT NOT NULL DEFAULT '',
  anh_r2_key TEXT NOT NULL DEFAULT '',
  anh_storage TEXT NOT NULL DEFAULT '',
  anh_mime TEXT NOT NULL DEFAULT '',
  anh_size_bytes INTEGER NOT NULL DEFAULT 0,
  da_xem INTEGER NOT NULL DEFAULT 0,
  ngay_tao TEXT NOT NULL DEFAULT ''
);
CREATE INDEX IF NOT EXISTS idx_dmx_gop_y_created ON dmx_gop_y (ngay_tao DESC);

-- Phiên bản App mới nhất lưu IPA trên R2 (tự động cập nhật & xóa bản cũ khi Release)
CREATE TABLE IF NOT EXISTS dmx_app_release (
  platform TEXT PRIMARY KEY,
  app_version TEXT NOT NULL DEFAULT '',
  build_number INTEGER NOT NULL DEFAULT 0,
  tag_name TEXT NOT NULL DEFAULT '',
  release_notes TEXT NOT NULL DEFAULT '',
  ipa_r2_key TEXT NOT NULL DEFAULT '',
  ipa_filename TEXT NOT NULL DEFAULT '',
  ipa_size_bytes INTEGER NOT NULL DEFAULT 0,
  release_url TEXT NOT NULL DEFAULT '',
  released_at TEXT NOT NULL DEFAULT ''
);



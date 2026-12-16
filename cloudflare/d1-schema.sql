-- Cloudflare D1 (SQLite) Schema for DMX-V2
-- Replaces Supabase Auth + PostgreSQL completely (100% Cloudflare D1 + R2)

PRAGMA foreign_keys = ON;

-- 1. Tài khoản đăng nhập DMX (PBKDF2-SHA256 100k + JWT HS256 + token_version)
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

-- 2. Chống brute-force đăng nhập (5 lần sai -> khóa 15 phút)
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

-- 5. Dữ liệu kinh doanh từng ngày theo tài khoản & siêu thị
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

-- 11. Metadata ảnh báo cáo đã lưu trên Cloudflare R2 (hoặc link ngoài ImgBB/Drive)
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

-- 12. Đánh dấu phiên bản ảnh đã gửi lên nhóm LINE trong ngày (tránh gửi trùng)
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

-- 14. Bộ đếm phiên bản 1 dòng để VPS poll chỉ đọc đúng 1 row/lần khi chưa có thay đổi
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

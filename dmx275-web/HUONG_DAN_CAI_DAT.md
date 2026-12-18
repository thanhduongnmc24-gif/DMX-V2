# Hướng Dẫn Cài Đặt & Nâng Cấp Web 275 Hợp Nhất App ĐMX Hub (Cloudflare Pages + Worker)

Phiên bản **Web 275 Hợp Nhất (Unified ĐMX Hub)** tích hợp **100% tính năng của App iOS ĐMX Hub** lên cùng nền tảng Web 275, tự động chuyển đổi giữa **2 chế độ giao diện**:
- **💻 Bàn làm việc PC (`>= 1024px`)**: Thanh điều hướng dọc bên trái, bảng nhập liệu rộng đa cột click-sửa trực tiếp, dán nhanh bảng BI (`Ctrl+V` TSV), kéo-thả / dán nhiều ảnh quét AI Gemini OCR cùng lúc, phân tích Excel `.xlsx` VTB & Tồn kho, xuất ảnh PNG / Excel.
- **📱 Di động PWA (Cài ra màn hình chính / Màn hình nhỏ)**: Thanh Bottom Tab Bar cố định dưới đáy tự động đổi theo vai trò, thẻ dọc gọn, mở trực tiếp Camera điện thoại để quét OCR báo cáo, chia sẻ nhanh ảnh PNG qua LINE/Zalo (`Web Share API`) và lưu bản chụp ngoại tuyến.

---

## Kiến Trúc Hạ Tầng Chuẩn: Gộp 1 D1 — Tách Riêng 2 R2

Để hệ thống hoạt động ổn định vĩnh viễn, đồng bộ tức thời 2 chiều giữa **App iOS ↔ Web 275 ↔ Bot LINE (OA & VPS)** và không bao giờ xung đột hạn mức xóa ảnh tự động:

1. **Gộp chung 1 Database Cloudflare D1 (`dmx-v2-db`)**:
   - Cả Worker `dmx-line-bot` và Pages `dmx275-web` cùng trỏ biến `DB` vào **`dmx-v2-db`** (`database_id: 7b8b9538-65da-426d-b6c7-35997b0455a0`).
   - Dữ liệu báo cáo ngày có bảng kiểm soát phiên bản `dmx_du_lieu_ngay_ver` và cơ chế cập nhật phân vùng (`PATCH /api/hub/day`) chống ghi đè khi App và Web cùng sửa.
   - **Không gián đoạn khi vừa `git push`**: Trước cả khi bạn đổi binding `DB` trên Pages Dashboard, Web 275 tự động dùng cầu nối bảo mật (`DMX_SYNC_SECRET`) sang Worker để đọc/ghi dữ liệu siêu thị bình thường.

2. **Giữ tách riêng 2 Bucket Cloudflare R2 (KHÔNG gộp R2)**:
   - **Pages `BUCKET` → `portal-images`**: Chứa ảnh Bài viết, Đơn hàng chưa giao, Check-in GPS của Web 275 (có cơ chế tự động dọn ảnh cũ nhất FIFO khi chạm trần **2 GB** xuống ~1.8 GB).
   - **Worker `R2_IMAGES` → `dmx-anh-bao-cao`**: Chứa ảnh JPEG báo cáo định kỳ gửi vào nhóm LINE của Bot VPS. Việc tách riêng 2 R2 đảm bảo bộ dọn FIFO 2 GB của Web không bao giờ xóa nhầm ảnh báo cáo LINE đang gửi và ngược lại.

---

## Phân Quyền 5 Cấp Tài Khoản Trên Web 275 Hợp Nhất

| Cấp tài khoản | Quyền trên tính năng App ĐMX Hub (`/api/hub/*`) | Quyền trên tính năng Web 275 sẵn có |
| :--- | :--- | :--- |
| **Chủ siêu thị / Admin** (`admin` hoặc TK App `dmx_users`) | Toàn quyền CRUD đa siêu thị, đặt Target `%`, khóa Gemini API, cấu hình Bot LINE (mã nhóm, lịch gửi, nhắc tương tác), Fanpage AI Messenger, Gộp D1. | Toàn quyền Quản trị tài khoản, Bài viết, Đơn hàng, Giá & Khuyến mãi, Lịch NV/PG, Check-in, Bản đồ. |
| **Quản trị viên / Trưởng ca** (`manager`) | Xem & nhập Doanh thu, Thi đua, Xếp hạng/Sức khỏe NV, Quét ảnh OCR, Nhận xét AI, Xuất ảnh/Excel. *(Chặn 403 xóa siêu thị, đổi Gemini Key, sửa token Bot/Fanpage)*. | Bài viết, Đơn hàng, Giá & Khuyến mãi, Lịch NV/PG, Check-in, Bản đồ khu vực. |
| **Nhân viên gắn MSNV** (`user` + `ma_nv`) | Tab **KPI Cá Nhân** chỉ xem đúng doanh thu, sức khỏe, ngành thi đua & lời khích lệ AI Truyền Lửa của chính `ma_nv` đó trên **mọi siêu thị có đóng góp**. Chỉ xem bảng chung nếu Admin bật *"Cho phép NV xem bảng siêu thị"*. Chặn 403 mọi thao tác sửa. | Bài viết, Đơn hàng, Giá & Khuyến mãi, Lịch NV, Check-in. |
| **Quản lý PG** (`pg_manager`) | **Chặn 403 tuyệt đối** toàn bộ dữ liệu kinh doanh & siêu thị. | Chỉ quản lý Lịch ca PG & Check-in PG. |
| **Khách / PG** (`guest`) | **Chặn 403 tuyệt đối** toàn bộ dữ liệu kinh doanh & siêu thị. | Chỉ đăng ký Lịch ca PG & Check-in GPS PG. |

---

## Các Bước Thao Tác Sau Khi Commit & Push Lên GitHub

Vì dự án đã kết nối tự động triển khai (GitHub → Cloudflare Pages / Worker & VPS):

### Bước 1: Commit & Push mã nguồn lên nhánh `main`
Giải nén đè các file đã thay đổi vào thư mục gốc của repo và đẩy lên GitHub:
```bash
git add .
git commit -m "Upgrade Web 275 Unified DMX Hub (PC + PWA, 1 D1, 2 R2, 5-tier RBAC)"
git push origin main
```

### Bước 2: Tự động khởi tạo 100% bảng & cột (Không cần mở D1 Console)
- **Không cần chạy tay `schema.sql`**: Ngay ở request đầu tiên sau khi Cloudflare tự deploy từ GitHub, code backend (`ensureUsersSchema` & `ensureUnifiedHubSchema`) tự động chạy `CREATE TABLE IF NOT EXISTS`, `ALTER TABLE` và `CREATE INDEX IF NOT EXISTS` cho toàn bộ 31 bảng và chỉ mục trên D1 mà vẫn giữ nguyên 100% dữ liệu cũ.

### Bước 3: Chuyển dữ liệu Web cũ từ `portal-db` sang `dmx-v2-db` (1 chạm, nếu đang dùng `portal-db` riêng)
1. Trước khi đổi Binding `DB` của Pages (khi Pages vẫn đang trỏ `DB` vào `portal-db`), mở trang Web 275 bằng tài khoản **Admin** → vào mục **Quản trị**.
2. Trong hộp **Hạ tầng D1 Hợp Nhất (`dmx-v2-db`)**, bấm nút **"Chuyển dữ liệu Web từ portal-db sang dmx-v2-db"**. Hệ thống sẽ sao chép toàn bộ tài khoản, bài viết, đơn hàng, lịch NV/PG, check-in, bản đồ sang `dmx-v2-db` mà không mất bất kỳ bản ghi nào.

### Bước 4: Trỏ Binding `DB` của Cloudflare Pages về chung `dmx-v2-db`
1. Vào **Cloudflare Dashboard → Workers & Pages → Project Web 275 → Settings → Bindings**:
   - **`DB`** (D1 database): Đổi từ `portal-db` sang **`dmx-v2-db`**.
   - **`BUCKET`** (R2 bucket): **Giữ nguyên `portal-images`** *(không đổi sang bucket của Bot LINE)*.
2. Kiểm tra mục **Settings → Variables and Secrets** của Pages đã có:
   - `JWT_SECRET`: Chuỗi bí mật ký phiên đăng nhập Web.
   - `DMX_SYNC_SECRET`: Trùng khớp với `DMX_SYNC_SECRET` bên Worker `dmx-line-bot` (để SSO 1 chạm từ App iOS sang Web hoạt động).
   - `DMX_WORKER_URL` *(tùy chọn)*: URL Worker nếu dùng tên miền Worker khác mặc định.
   - `GEMINI_API_KEY` *(tùy chọn)*: Khóa Gemini dự phòng trên server khi siêu thị chưa nhập key riêng.
3. Vào tab **Deployments → Retry deployment** lần gần nhất để áp dụng Binding `DB = dmx-v2-db`.

### Bước 5: Gắn Mã Nhân Viên (MSNV) cho tài khoản Nhân viên
1. Vào **Web 275 → Quản trị** (hoặc từ **App iOS → Bản đồ → Web Vệ Tinh → Tab TK Web**).
2. Khi tạo mới hoặc bấm **Sửa / MSNV** trên tài khoản vai trò **Nhân viên**, điền đúng **Mã nhân viên (VD: `24939`)** trùng với mã trên bảng BI Điện Máy Xanh.
3. Khi nhân viên đó đăng nhập trên Web/PWA, tab **KPI Cá Nhân** sẽ tự động tổng hợp doanh thu, sức khỏe, ngành hàng thi đua và lời khích lệ AI trên tất cả các siêu thị mà nhân viên đó có đóng góp doanh thu.

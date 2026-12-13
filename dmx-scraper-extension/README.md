# DMX Product Scraper — Extension cào sản phẩm Điện Máy Xanh ra Excel

Extension Chrome / Edge / Cốc Cốc giúp bạn mở bất kỳ trang ngành hàng nào trên `dienmayxanh.com` (như Tủ lạnh, Tivi, Máy giặt, Điều hòa...), tự động bấm nút **Xem thêm** cho tới khi bung hết toàn bộ sản phẩm, rồi xuất thẳng ra file **Excel (.xlsx)** hoặc **CSV**.

## Cách cài đặt (chỉ mất 30 giây)
1. Mở Chrome hoặc Microsoft Edge, gõ vào thanh địa chỉ: `chrome://extensions` (hoặc `edge://extensions`).
2. Bật công tắc **Developer mode (Chế độ dành cho nhà phát triển)** ở góc trên bên phải.
3. Bấm **Load unpacked (Tải tiện ích đã giải nén)** và chọn thư mục `dmx-scraper-extension` này.

## Cách sử dụng
1. Mở trang ngành hàng bất kỳ trên `https://www.dienmayxanh.com` (ví dụ: `https://www.dienmayxanh.com/tu-lanh`).
2. Bấm vào biểu tượng extension **DMX Product Scraper** trên thanh công cụ trình duyệt.
3. Chọn:
   - **🔄 Tải hết + Cào**: Tự động bấm nút *"Xem thêm"* liên tục (đặt số lần = `0` để tải sạch toàn bộ trang), có nút **⏹ Dừng** bất kỳ lúc nào.
   - **⚡ Cào trang này**: Cào nhanh ngay các sản phẩm đang hiển thị.
4. Bấm **📊 Xuất Excel (.xlsx)** để tải file Excel (gồm đủ 8 cột: `STT`, `Tên sản phẩm`, `Giá bán`, `Giá gốc`, `Giảm (%)`, `Khuyến mãi / Quà tặng`, `Link sản phẩm`, `Link ảnh`).

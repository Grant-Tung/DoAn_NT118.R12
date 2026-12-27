# Checklist Kiểm Thử 2 Điện Thoại — Người 3 (Map, Cài đặt, QA)

> Tài liệu dùng để test trực tiếp trên 2 điện thoại Android (máy A & máy B), ghi nhận lỗi kèm ảnh chụp màn hình và gửi lại nhóm.

---

## Phần A — Test NGAY trên bản hiện tại (Local / Offline)

### 1. Bản đồ (Map)
- [ ] Mở tab **Bản đồ**: bản đồ chiếm gần trọn màn hình, sheet đáy thu gọn ở mức peek (`Gợi ý gần đây`), không có tab Bạn bè / Sự kiện / thẻ chuyến cũ.
- [ ] Kéo sheet đáy lên nửa màn → kéo hết cỡ → vuốt mạnh xuống hết cỡ → chạm vào bản đồ: **sheet không bao giờ biến mất**, luôn còn tay cầm phía trên thanh pill điều hướng.
- [ ] Đổi thành phố trên góc trái (`Hà Nội` / `Đà Lạt` / `Huế` / `Tất cả`): bản đồ bay đúng vùng và danh sách gợi ý cập nhật theo thành phố.
- [ ] Bấm từng chip lọc: `Quán ăn`, `Ăn đêm`, `Cà phê`, `Điểm tham quan` → ghim và danh sách gợi ý lọc đúng; bấm lại chip đang chọn để bỏ lọc.
- [ ] Gõ từ khóa vào ô **Tìm địa điểm** (vd: `"Giảng"`, `"Phở"`, `"Hoàn Kiếm"`): lọc được **cả quán ăn lẫn địa điểm**.
- [ ] Chạm 1 ghim trên bản đồ → hiện thẻ nhỏ phía trên thanh pill (không bị pill che), gồm: **Chỉ đường**, **Thêm vào chuyến**, **Chi tiết**, nút đóng `×`.
- [ ] Bấm **Chỉ đường** → mở đúng ứng dụng **Google Maps** bên ngoài với đúng tọa độ điểm đến.
- [ ] Bấm **Đã lưu** (góc phải) → lọc `Tất cả / Địa điểm / Quán ăn` → chạm 1 mục → đóng sheet, bay tới ghim hồng và hiện thẻ tóm tắt.
- [ ] Bật chế độ máy bay (tắt mạng) → banner `"Không tải được bản đồ"` hiện rõ, **không che nút Đã lưu**, bấm **Thử lại** khi bật lại mạng thì bản đồ tải lại được.
- [ ] Test lại màn Bản đồ ở **Chế độ Tối (Dark Mode)**.

### 2. Cài đặt (Settings)
- [ ] Mở tab **Hồ sơ** → bấm bánh răng **Cài đặt**: đúng **4 nhóm** (`Tài khoản`, `Ứng dụng`, `Dữ liệu`, `Giới thiệu`), không còn mục Ví sao, Giới thiệu bạn bè nhận thưởng, Gói PRO hay Booking.
- [ ] Nhóm **Tài khoản**:
  - Bấm `Hồ sơ cá nhân` → quay về Hồ sơ.
  - Bấm `Thông tin đăng nhập` → hiện đúng tên hiển thị, `@username`, email.
- [ ] Nhóm **Ứng dụng**:
  - Đổi **Giao diện** `Sáng` ↔ `Tối` → toàn bộ app đổi màu mượt, không chữ mờ/tràn khung.
  - Đổi **Ngôn ngữ** `Tiếng Việt` ↔ `English` → đổi locale thật, mở lại app vẫn nhớ.
  - Bấm `Thông báo` → mở màn Thông báo.
- [ ] Nhóm **Dữ liệu**:
  - Bấm `Đặt lại dữ liệu mẫu` → xác nhận → chuyến đi/bài viết/mục lưu tự tạo bị xóa, app về trạng thái mẫu ban đầu.
- [ ] Nhóm **Giới thiệu**:
  - Bấm `Phiên bản app` → mở màn kiểm tra cập nhật.
- [ ] Cuộn xuống đáy: nút `Đăng xuất` và nút `Xóa tài khoản` (nhỏ) **nằm trọn phía trên thanh pill**, không bị che ở cả màn nhỏ.
- [ ] Bấm `Đăng xuất` → quay về màn Đăng nhập, tắt mở lại app không tự đăng nhập lại.

### 3. Luồng chính khác (Smoke test offline)
- [ ] **Đăng nhập demo** 1 chạm → tắt app mở lại vẫn giữ phiên đăng nhập.
- [ ] **Bảng tin (Feed)**: cuộn mượt, bấm vào lịch trình chia sẻ → mở chi tiết chuyến công khai → bấm dùng lịch trình.
- [ ] **Tạo chuyến đi 4 bước** (từ nút `+` giữa) → lưu xong mở thẳng chi tiết chuyến 4 tab (`Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú`).
- [ ] **Chi tiêu**: thêm khoản chi mới → tổng chi & biểu đồ donut cập nhật, tab quyết toán hiện đúng số tiền chia nợ.
- [ ] **Đăng bài** từ nút `Viết bài` ở Hồ sơ → bài mới hiện đầu Feed và tab Bài viết.

---

## Phần B — Test 2 Điện Thoại Khi Người 1 + Người 2 Hoàn Thành (Server Thật)

> Điều kiện: Người 1 đưa link server thật (Render HTTPS) và Người 2 build APK với `--dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=<link-server>`.
> Chuẩn bị: **Máy A** (Wi-Fi) đăng nhập tài khoản 1 (`tung@demo.local` / `demo1234`), **Máy B** (4G/mạng khác) đăng nhập tài khoản 2 (tài khoản bạn bè trong seed hoặc đăng ký mới).

- [ ] **Test 1 — Gọi API khác mạng:** Cả Máy A (Wi-Fi) và Máy B (4G) đăng nhập thành công, tải được danh sách chuyến đi, địa điểm, review, thông báo từ server thật.
- [ ] **Test 2 — Chia sẻ chuyến qua mã mời (2 máy, 2 tài khoản):**
  1. Máy A tạo chuyến đi mới (hoặc mở chuyến sẵn có) → lấy **mã mời** (ví dụ `HN1226` / `QT4D26` / mã mới sinh).
  2. Máy B bấm nút `+` → **Tham gia chuyến đi** → nhập mã mời từ Máy A.
  3. Kiểm tra Máy B vào được đúng chuyến đó, thấy đúng tên chuyến, lịch trình và số thành viên tăng lên.
- [ ] **Test 3 — Đồng bộ chi tiêu:**
  1. Máy A thêm 1 khoản chi trong chuyến chung (chia cho cả A và B).
  2. Máy B kéo làm mới (hoặc mở lại tab Chi tiêu) → thấy đúng khoản chi mới, tổng chi và bảng quyết toán "Ai trả cho ai" khớp nhau trên cả 2 máy.
- [ ] **Test 4 — Review địa điểm:**
  1. Máy A viết review cho 1 địa điểm.
  2. Máy B mở địa điểm đó → thấy review mới của Máy A.
- [ ] **Test 5 — Mất mạng vẫn dùng được (Offline fallback):**
  1. Tắt Wi-Fi + 4G trên Máy A.
  2. Mở lại danh sách chuyến đi, bản đồ, địa điểm → app không crash, vẫn hiện dữ liệu cache/mẫu dự phòng và hiện banner mất mạng.
  3. Bật lại mạng → app hoạt động bình thường trở lại.

---

## Mẫu Ghi Lỗi Gửi Nhóm

```text
[BUG #<số>] <Mô tả ngắn gọn lỗi>
- Thiết bị: <VD: Xiaomi Redmi Note 12 / Android 13> | Mạng: <Wi-Fi / 4G / Offline>
- Tài khoản: <VD: tung@demo.local> | Màn hình: <VD: Bản đồ / Chi tiết chuyến>
- Các bước tái hiện:
  1. ...
  2. ...
- Kết quả thực tế: <App bị gì? Tràn chữ / crash / không tải / sai số?>
- Kết quả mong đợi: <Đáng lẽ phải ra sao?>
- Ảnh/Video đính kèm: <gửi kèm screenshot>
```

---

## Lỗi Test Tự Động Đã Phát Hiện Sau Commit `bdf584a` (Gửi Nhóm)

Trong quá trình chạy full test suite (`flutter test`) sau commit `bdf584a` (*Simplify feed, map and settings*), phần **Map & Cài đặt** đã được sửa xanh 100%, còn các test bên dưới thuộc phạm vi **Feed / Profile / Chat / Lookback** của nhóm cần rà lại:
1. `test/feed_loading_test.dart` (5 test fail) & `test/feed_mixed_reviews_test.dart` (4 test fail) — lỗi `scrollUntilVisible` / cấu trúc Feed mới sau `bdf584a`.
2. `test/dark_mode_language_test.dart` — `dark mode Explore không tràn 3 viewport` fail.
3. `test/overflow_sweep_test.dart` (3 viewport `360x800`, `392x851`, `320x700`) fail.
4. `test/profile_settings_wallet_test.dart` — `Profile blogger` fail.
5. `test/search_notifications_chat_marketplace_passport_test.dart` — `ChatInbox: render + loc tab Chua doc / Nhom / Dat cho` fail (do đã gỡ tab Đặt chỗ ở `bdf584a`).
6. `test/trip_lookback_test.dart` (2 test) & `test/create_trip_expense_test.dart` (1 test) & `test/remote_data_parsing_test.dart` (1 test) & `test/performance_test.dart` (1 test).

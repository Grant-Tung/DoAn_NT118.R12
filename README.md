# TravelPlanner

Ứng dụng Android lập kế hoạch chuyến du lịch, đồ án môn NT118 của Nhóm 5.
Ý tưởng của nhóm là gom việc chuẩn bị một chuyến đi vào một nơi: xem chuyến
đi được chia sẻ và quán ăn gợi ý, copy lịch trình hay về thành chuyến của
mình, lên lịch theo ngày, ghi chi tiêu chia tiền nhóm, chia sẻ chuyến cho
bạn bè bằng mã mời, tìm quán gần điểm đến trên bản đồ và chat ngay trong
chuyến đi.

## Tính năng chính

| Nhóm | Tính năng |
|---|---|
| Trang chủ | Bài review và chuyến đi được chia sẻ của bạn bè, bấm "Dùng lịch trình này" để tạo chuyến của mình |
| Chuyến đi | Tạo chuyến 4 bước, lịch trình theo ngày, tham gia chuyến bằng mã mời, chia sẻ mã cho điện thoại khác |
| Chi tiêu | Ghi khoản chi trong chuyến, tổng chi tự cộng, xem ai cần trả cho ai |
| Bản đồ | Ghim địa điểm và quán ăn theo thành phố, lọc quán ăn, ăn đêm, cà phê, điểm tham quan, thêm vào chuyến, nút chỉ đường mở Google Maps |
| Gợi ý | Sự kiện, tour, khách sạn và quán ăn để tham khảo kèm giá, app không hỗ trợ đặt chỗ |
| Chat | Phòng chat riêng cho từng chuyến đi, bảng tin và chat tự làm mới để thấy bài và tin nhắn mới |
| Đánh giá, thông báo | Chấm sao, viết nhận xét địa điểm, danh sách thông báo |
| Trợ lý Grunt | Hỏi gợi ý lịch trình và quán ngon, trả lời bằng nội dung có sẵn trong app |
| Hồ sơ, cài đặt | Chuyến đi của tôi, mục đã lưu, giao diện sáng tối, tiếng Việt và tiếng Anh, đặt lại dữ liệu mẫu |

## Công nghệ

- **Ứng dụng:** Flutter, Dart, Riverpod quản lý trạng thái, go_router điều
  hướng, flutter_map với bản đồ OpenStreetMap, lưu dữ liệu trên máy bằng
  shared_preferences và flutter_secure_storage.
- **Backend:** Python, FastAPI, SQLite, mật khẩu mã hóa bcrypt, đăng nhập
  bằng token JWT, đóng gói Docker và triển khai trên Render.
- **API:** contract 15 endpoint cốt lõi cho đăng nhập, chuyến đi, chi tiêu,
  địa điểm, đánh giá và thông báo, xem `docs/API_CONTRACT.md`.

Mã ứng dụng chia theo tính năng, mỗi tính năng gồm ba lớp giao diện, xử lý
và dữ liệu, để khi nối server chỉ thay lớp dữ liệu. Chi tiết xem
`ARCHITECTURE.md`.

## Cách chạy

Chạy với dữ liệu mẫu có sẵn trong app, không cần server:

```bash
flutter pub get
flutter run
```

Chạy nối với backend của nhóm trên Render:

```bash
flutter run --dart-define=USE_MOCK_DATA=false --dart-define=API_BASE_URL=https://travelplanner-api-nhom5.onrender.com
```

Server dùng gói miễn phí nên lần gọi đầu sau thời gian không dùng sẽ chậm
vì dịch vụ cần thức dậy. Tài khoản demo trên server là `tung@demo.local`,
mật khẩu `demo1234`. Trong app cũng có đăng nhập demo một chạm để xem thử
nhanh với dữ liệu mẫu.

Chạy kiểm thử:

```bash
flutter test
cd backend && python -m pytest
```

## Giới hạn hiện tại

- Dữ liệu địa điểm và quán ăn tập trung ở Hà Nội, Huế và Đà Lạt.
- Bảng tin và chat cập nhật bằng cách hỏi lại server mỗi 5 giây, chưa phải
  thời gian thực.
- App chỉ gợi ý địa điểm và lên kế hoạch, không đặt chỗ hay thanh toán.
- Server miễn phí không giữ dữ liệu tự thêm khi khởi động lại, dữ liệu demo
  được nạp lại lúc khởi động.

## Giấy phép

MIT, xem file `LICENSE`.

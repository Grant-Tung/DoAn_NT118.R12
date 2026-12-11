# Kiến trúc TravelPlanner

Tài liệu này mô tả cách app TravelPlanner được tổ chức: cấu trúc thư mục, cách
dữ liệu chạy qua các lớp, điều hướng, lưu trữ cục bộ và bảng đối chiếu từng
tính năng với module code tương ứng.

## 1. Tổng quan

TravelPlanner là app du lịch viết bằng Flutter (Dart), package `travelplanner`,
applicationId Android `com.travelplanner.app`. App chạy độc lập trên máy: dữ
liệu mẫu (địa điểm, quán ăn, chuyến đi, bài đăng...) được đóng gói sẵn trong
app theo thành phố — Hà Nội, Huế, Đà Lạt là chính — còn dữ liệu người dùng tự
tạo được lưu cục bộ trên thiết bị, mở lại app vẫn còn. Lớp mạng vẫn được tách
riêng để sau này nối máy chủ thật mà không phải sửa giao diện.

Công nghệ chính:

| Hạng mục | Lựa chọn |
|---|---|
| Giao diện | Flutter, Material, font Be Vietnam Pro |
| Quản lý trạng thái | Riverpod (`flutter_riverpod`) |
| Điều hướng | `go_router`, khung 4 tab chính + nút cộng ở giữa |
| Bản đồ | `flutter_map` với tile OpenStreetMap, `latlong2` |
| Lưu trữ cục bộ | `shared_preferences` (dữ liệu người dùng), `flutter_secure_storage` (thông tin đăng nhập) |
| Mạng | `dio`, đệm ảnh bằng `cached_network_image` |
| Thiết bị | `camera`, `image_picker`, `geolocator`, `mobile_scanner`, `qr_flutter` |
| Xuất file | `pdf`, `share_plus`, `path_provider` |
| Khác | `connectivity_plus` (trạng thái mạng), `app_links` (deep link), `home_widget` (widget màn hình chính Android) |

Ngôn ngữ thiết kế: màu chủ đạo xanh dương sáng `#10A3FE`, nhấn hồng/cam dùng
tiết chế cho sao, tim và huy hiệu; thẻ trắng bo góc 16 trên nền sáng xám nhẹ;
chế độ tối nền xanh đen `#0A0F1D` giữ nguyên màu chủ đạo. Ảnh luôn nằm trong
khung tỉ lệ cố định theo loại thẻ (hero 16:9, thẻ dọc 4:5, thumbnail vuông),
bo góc 12–20. Thanh điều hướng nổi dạng viên thuốc ở đáy màn hình, nút cộng ở
giữa mở menu 4 lựa chọn: Check-in, Thêm chi tiêu, Tham gia chuyến đi, Tạo lịch
trình. Tiền tệ hiển thị VND có dấu chấm phân cách nghìn, thẻ tóm tắt rút gọn
kiểu "9,87 triệu".

## 2. Cấu trúc thư mục

Kiến trúc feature-first: mỗi tính năng là một thư mục độc lập trong
`lib/features/`, bên trong chia ba lớp `presentation` (màn hình, widget),
`application` (provider Riverpod, logic điều phối) và `data` (model,
repository). Phần dùng chung toàn app nằm ở `lib/core/`, widget dùng chung ở
`lib/shared/`.

```
lib/
  main.dart                  Khởi động app, bọc ProviderScope
  core/
    config/                  Cấu hình môi trường qua --dart-define, cấu hình app
    router/                  Khai báo route theo nhóm tính năng, khung 4 tab
    theme/                   Bảng màu, theme sáng/tối, provider đổi theme
    localization/            Bảng chuỗi giao diện, provider ngôn ngữ
    network/                 DioClient dùng chung
    storage/                 SharedPreferences và lưu trữ an toàn
    offline/                 Theo dõi kết nối, banner mất mạng, hàng đợi thao tác
    deeplink/                Phân tích và xử lý liên kết mở app
    files/                   Tải file lên khi có máy chủ
    realtime/                Kênh cập nhật thời gian thực cho chuyến đi
  features/
    <tính-năng>/
      presentation/          Màn hình và widget riêng của tính năng
      application/           Provider, notifier, trạng thái của tính năng
      data/                  Model, repository, dữ liệu mẫu của tính năng
  shared/
    widgets/                 Ảnh có đệm, toast, trình xem ảnh, linh vật Grunt,
                             trạng thái tải và các widget giao diện chung
assets/
  images/places|food|people|feed/   Ảnh đóng gói sẵn (nguồn: images/ATTRIBUTION.md)
  fonts/                     Be Vietnam Pro, nhiều độ đậm
test/                        Kiểm thử widget và logic theo tính năng
android/                     Cấu hình Android, widget màn hình chính
```

Một số module nhỏ chỉ có hai lớp (ví dụ module chỉ cần `application` + `data`
vì màn hình của nó nằm ở module khác, hoặc chỉ có `presentation` vì dùng dữ
liệu của module khác). Nguyên tắc chung vẫn là: giao diện không tự lấy dữ
liệu, mọi truy cập dữ liệu đi qua repository của module.

## 3. Luồng dữ liệu

```
Màn hình (presentation)
   │  đọc trạng thái, gọi hành động
   ▼
Provider / Notifier (application, Riverpod)
   │  gọi repository
   ▼
Repository (data)
   ├── Dữ liệu mẫu đóng gói trong app (theo thành phố)
   ├── Lưu trữ cục bộ SharedPreferences (dữ liệu người dùng tạo, dạng JSON)
   └── DioClient (khi cấu hình địa chỉ máy chủ qua --dart-define)
```

- Repository là điểm duy nhất biết dữ liệu đến từ đâu. Màn hình và provider
  chỉ làm việc với model của module, nên đổi nguồn dữ liệu không ảnh hưởng
  giao diện.
- Mặc định app dùng dữ liệu mẫu cục bộ nên chạy được không cần mạng và không
  cần máy chủ. Khi truyền `--dart-define=API_BASE_URL=...`, repository ưu tiên
  dữ liệu từ máy chủ và tự quay về dữ liệu mẫu nếu máy chủ lỗi hoặc trả rỗng,
  để màn hình không bao giờ trống.
- Khóa API cho chat trợ lý Grunt cũng truyền qua `--dart-define` lúc chạy,
  không nằm trong mã nguồn. Không có khóa, Grunt trả lời bằng nội dung có sẵn
  theo ngữ cảnh du lịch.
- Dữ liệu người dùng tạo (chuyến đi, bài đăng, đánh giá, ghi chú, ảnh kỷ
  niệm, tin nhắn, mục đã lưu, lựa chọn theme/ngôn ngữ) lưu bằng
  SharedPreferences dạng JSON qua lớp storage ở `core/storage`. Xóa dữ liệu
  app thì quay về trạng thái mẫu ban đầu.
- Trạng thái đăng nhập lưu bằng `flutter_secure_storage`. Đăng nhập một chạm
  hoặc tài khoản demo `tung` / `demo1234` đều vào hồ sơ Công Tùng
  (`@congtung.di`, mã mời `TP-CONGTUNG`) với bài đăng và chuyến đi có sẵn.

## 4. Điều hướng

Điều hướng bằng `go_router`. Bốn tab chính nằm trong một khung điều hướng
chung (thanh viên thuốc nổi, nút cộng ở giữa): Trang chủ (bảng tin), Bản đồ,
Chat, Hồ sơ. Các màn còn lại mở dạng trang đẩy lên trên khung. Route được khai
báo theo nhóm tính năng trong `core/router/`, mỗi nhóm một file, ghép lại ở
router chính. Deep link từ liên kết chia sẻ được phân tích ở `core/deeplink`
rồi chuyển thành route tương ứng.

Nhóm route chính:

| Nhóm | Route tiêu biểu | Nội dung |
|---|---|---|
| Khởi động, tài khoản | `/splash`, `/onboarding`, `/legal`, `/auth` | Màn chào, giới thiệu, điều khoản, đăng nhập |
| Trang chủ, bảng tin | `/home`, `/home/post/:id` | Bảng tin, chi tiết bài đăng |
| Bản đồ, khám phá | `/map`, `/map/explore`, `/place/:id`, `/food/:id` | Bản đồ, khám phá theo thành phố, chi tiết địa điểm và quán ăn |
| Chuyến đi | `/trips`, `/trips/create`, `/trips/join`, `/trips/:id`, `/shared-trip/:id`, `/ai-trip` | Danh sách, tạo, tham gia bằng mã, chi tiết, chuyến công khai, gợi ý lịch trình |
| Chi tiêu, ví | `/budget/add`, `/trips/:id/settlement`, `/wallet` | Thêm chi tiêu, quyết toán chia tiền, ví sao |
| Check-in, thử thách | `/checkin`, `/camera`, `/quests`, `/quests/ar`, `/quests/builder` | Check-in, camera, thử thách QR |
| Chat | `/chat`, `/chat/:id` | Hộp thư, cuộc trò chuyện (gồm trợ lý Grunt) |
| Hồ sơ, cài đặt | `/profile`, `/profile/settings`, `/users/:id` | Hồ sơ của mình, cài đặt, hồ sơ người khác |
| Khám phá thêm | `/events`, `/marketplace`, `/search`, `/saved-collections`, `/notifications`, `/passport` | Sự kiện, chợ du lịch, tìm kiếm, đã lưu, thông báo, passport |
| Kỷ niệm, xuất file | `/lookback`, `/travel-book`, `/trips/:id/export`, `/photos` | Kỷ niệm chuyến đi, sổ tay du lịch, xuất PDF, xem ảnh |
| Khác | `/stars`, `/subscription`, `/partner`, `/contributions`, `/tracker`, `/social-location`, `/my-reports`, `/admin/places`, `/app-update` | Sao thưởng, gói đăng ký, đối tác, đóng góp, theo dõi vị trí, chia sẻ vị trí, báo cáo, quản trị địa điểm, cập nhật app |

## 5. Bảng tính năng và module code

| Tính năng | Module trong `lib/features/` |
|---|---|
| Màn chào, giới thiệu, điều khoản | `onboarding` |
| Đăng nhập, tài khoản demo | `auth` |
| Bảng tin trang chủ, bài đăng, chi tiết bài | `feed` (trang chủ) và `home` (các mục gợi ý trên trang chủ) |
| Khám phá theo thành phố, chi tiết địa điểm, chi tiết quán ăn, tour và hoạt động quanh điểm đến | `explore` |
| Bản đồ, pin địa điểm, sheet thông tin | `map` |
| Lộ trình theo ngày trên bản đồ | `routes` |
| Danh sách chuyến, tạo chuyến, tham gia bằng mã, chi tiết chuyến, chuyến công khai, gợi ý lịch trình tự động | `trip_detail`, dữ liệu chuyến công khai ở `trips` |
| Chi tiêu nhóm, quyết toán chia tiền, ví sao | `budget`, sao thưởng ở `stars` |
| Check-in, camera trong app | `checkin`, dữ liệu check-in ở `checkins` |
| Thử thách, quét QR, tạo thử thách | `quest` |
| Hộp thư chat, cuộc trò chuyện | `chat` |
| Trợ lý chat Grunt | `assistant` |
| Hồ sơ cá nhân, hồ sơ người khác, cài đặt (sáng/tối, ngôn ngữ, giới thiệu bạn bè) | `profile` |
| Passport tỉnh đã đến, tiến độ khám phá | `passport` |
| Sự kiện và gặp gỡ | `events` |
| Chợ du lịch, giỏ hàng, thanh toán, chat với người bán | `marketplace` |
| Tìm kiếm địa điểm, món ăn, chuyến đi, người dùng | `search` |
| Thông báo | `notifications` |
| Bộ sưu tập đã lưu | `saved_items` |
| Kỷ niệm chuyến đi đã qua | `trip_lookback` |
| Sổ tay du lịch PDF | `travel_book` |
| Xuất lịch trình PDF | `itinerary_export` |
| Theo dõi vị trí trong chuyến | `tracker` |
| Chia sẻ vị trí với bạn bè | `social_location_share` |
| Gói đăng ký | `subscription` |
| Đối tác cung cấp dịch vụ | `partner` |
| Đóng góp địa điểm, nội dung | `contribution` |
| Báo cáo vi phạm của tôi | `moderation` |
| Quản trị địa điểm (tài khoản quản trị) | `admin_places` |
| Widget màn hình chính Android | `home_widget` |
| Kiểm tra cập nhật app | `app_update` |
| Gợi ý địa chỉ, tìm đường | `goong` |

Hồ sơ cá nhân theo hướng travel blogger: ảnh bìa, avatar, thống kê bài đăng /
chuyến đi / tỉnh đã đi / người theo dõi, các tab Bài đăng, Chuyến đi, Đã lưu,
Đánh giá. Đăng bài đi qua nút Viết bài ở hồ sơ; bài đăng xong hiện trên bảng
tin và tab Bài đăng. Giới thiệu bạn bè nằm trong Cài đặt.

## 6. Theme, ngôn ngữ, trạng thái

- Theme sáng/tối định nghĩa ở `core/theme`, chuyển trong Cài đặt và được nhớ
  lại. Màu và độ tương phản giữ dễ đọc ở cả hai chế độ, ảnh không bị ám màu.
- Chuỗi giao diện tập trung ở `core/localization`, chuyển Việt/Anh trong Cài
  đặt, áp dụng trên các màn chính; tiền tệ luôn là VND.
- Trạng thái toàn app (theme, ngôn ngữ, đăng nhập, kết nối mạng) là provider
  ở `core/`; trạng thái từng tính năng nằm trong lớp `application` của module
  đó. Widget chỉ đọc provider và gọi hành động, không giữ logic dữ liệu.

## 7. Kiểm thử

Thư mục `test/` chứa kiểm thử widget và logic theo từng tính năng (bảng tin,
khám phá, tạo chuyến và chi tiêu, check-in, hồ sơ và cài đặt, tìm kiếm, thông
báo, chat, chợ du lịch, passport...), chạy bằng `flutter test`. Kiểm tra tĩnh
bằng `flutter analyze`.

## 8. Hướng mở rộng kiến trúc

- Nối máy chủ thật: chỉ cần cấu hình `API_BASE_URL`, repository đã tách sẵn
  nguồn dữ liệu; bổ sung đồng bộ dữ liệu người dùng và thông báo đẩy.
- Nhóm chat riêng cho từng chuyến đi chung, dùng chung hạ tầng `chat` và kênh
  thời gian thực ở `core/realtime`.
- Đặt tour, đặt phòng khách sạn, đặt vé sự kiện với mã xác nhận, mở rộng từ
  `explore`, `events` và `marketplace` hiện có.
- Hoàn thiện chế độ tối và đa ngôn ngữ trên mọi màn hình.

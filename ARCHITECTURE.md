# Kiến trúc TravelPlanner

Tài liệu này mô tả cách app TravelPlanner được tổ chức: cấu trúc thư mục, cách
dữ liệu chạy qua các lớp, điều hướng, lưu trữ trên máy và danh sách module
tính năng.

## 1. Tổng quan

TravelPlanner là app du lịch viết bằng Flutter (Dart), package `travelplanner`,
applicationId Android `com.travelplanner.app`. App chạy độc lập trên máy theo
hướng local-first: dữ liệu mẫu (địa điểm, quán ăn, sự kiện, tour, khách sạn,
bài đăng, chuyến đi công khai...) được đóng gói sẵn trong app, tập trung ở 3
thành phố Hà Nội, Huế, Đà Lạt; dữ liệu người dùng tự tạo được lưu cục bộ trên
thiết bị, mở lại app vẫn còn. Không cần server để chạy. Lớp mạng được tách
riêng trong `core/network` để khi cần nối máy chủ thật thì chỉ sửa ở tầng
repository, không phải sửa giao diện.

Công nghệ chính (theo `pubspec.yaml`):

| Hạng mục | Lựa chọn |
|---|---|
| Giao diện | Flutter, Material, font Be Vietnam Pro |
| Quản lý trạng thái | Riverpod (`flutter_riverpod`) |
| Điều hướng | `go_router`, khung 4 tab chính + nút cộng ở giữa |
| Bản đồ | `flutter_map` với tile OpenStreetMap, `latlong2` |
| Lưu trữ cục bộ | `shared_preferences` (dữ liệu người dùng tạo), `flutter_secure_storage` (thông tin đăng nhập) |
| Mạng | `dio`, đệm ảnh bằng `cached_network_image` |
| Thiết bị | `camera`, `image_picker`, `geolocator`, `mobile_scanner`, `qr_flutter` |
| Xuất file | `pdf`, `share_plus`, `path_provider` |
| Khác | `connectivity_plus` (trạng thái mạng), `app_links` + `receive_sharing_intent` (deep link, nhận chia sẻ), `home_widget` (widget màn hình chính Android), `package_info_plus` |

Ngôn ngữ thiết kế: màu chủ đạo xanh dương sáng `#10A3FE`, nhấn hồng/cam dùng
tiết chế cho sao, tim và huy hiệu; thẻ trắng bo góc 16 trên nền sáng xám nhẹ;
chế độ tối nền xanh đen `#0A0F1D` giữ nguyên màu chủ đạo. Ảnh luôn nằm trong
khung tỉ lệ cố định theo loại thẻ (hero 16:9, thẻ dọc 4:5, thumbnail vuông),
bo góc 12–20. Thanh điều hướng nổi dạng viên thuốc ở đáy màn hình, nút cộng ở
giữa mở menu 4 lựa chọn: Check-in, Thêm chi tiêu, Tham gia chuyến đi, Tạo lịch
trình. Tiền tệ hiển thị VND có dấu chấm phân cách nghìn, thẻ tóm tắt rút gọn
kiểu "9,87 triệu".

## 2. Cấu trúc thư mục

Kiến trúc feature-first theo Clean Architecture: mỗi tính năng là một thư mục
độc lập trong `lib/features/` (hiện có 38 module), bên trong chia ba lớp
`presentation` (màn hình, widget), `application` (provider Riverpod, logic
điều phối) và `data` (model, repository). Phần dùng chung toàn app nằm ở
`lib/core/`, widget dùng chung ở `lib/shared/`.

```
lib/
  main.dart                  Khởi động app, bọc ProviderScope
  core/
    config/                  Cấu hình môi trường qua --dart-define
                             (EnvConfig: API_BASE_URL, AI_API_KEY,
                             AI_BASE_URL, AI_MODEL...)
    router/                  Khai báo route theo nhóm tính năng, khung 4 tab
    theme/                   Bảng màu, theme sáng/tối, provider đổi theme
    localization/            Bảng chuỗi giao diện Việt/Anh, provider ngôn ngữ
    network/                 DioClient dùng chung
    storage/                 LocalDemoStore (dữ liệu demo trên máy),
                             PrefsService, lưu trữ an toàn
    offline/                 Theo dõi kết nối mạng, banner mất mạng
    deeplink/                Phân tích và xử lý liên kết mở app
    files/                   Xử lý file
    realtime/                Kênh cập nhật thời gian thực
  features/
    <tính-năng>/
      presentation/          Màn hình và widget riêng của tính năng
      application/           Provider, notifier, trạng thái của tính năng
      data/                  Model, repository, dữ liệu mẫu của tính năng
  shared/
    widgets/                 Ảnh có đệm, toast, trình xem ảnh, linh vật Grunt,
                             trạng thái tải và các widget giao diện chung
    profile_slug.dart        Hàm dùng chung liên quan hồ sơ người dùng
assets/
  images/places|food|people|feed/   Ảnh đóng gói sẵn
  images/grunt_mascot.png           Linh vật Grunt
  fonts/                     Be Vietnam Pro, nhiều độ đậm
test/                        Kiểm thử widget và logic theo tính năng
android/                     Cấu hình Android, widget màn hình chính
```

Một số module nhỏ chỉ có hai lớp (ví dụ module chỉ cần `application` + `data`
vì màn hình của nó nằm ở module khác, hoặc chỉ có `presentation` vì dùng dữ
liệu của module khác). Nguyên tắc chung vẫn là: giao diện không tự lấy dữ
liệu, mọi truy cập dữ liệu đi qua provider và repository của module.

## 3. Nguồn dữ liệu: MockCatalog và LocalDemoStore

App có hai nguồn dữ liệu chính, và repository của từng module là nơi ghép hai
nguồn này lại trước khi đưa lên giao diện.

**MockCatalog** (`lib/features/explore/data/mock_catalog.dart`) là nguồn dữ
liệu mẫu duy nhất của app: địa điểm, món ăn/quán ăn, sự kiện, tour/hoạt động
và khách sạn cho 3 thành phố chính Hà Nội, Huế, Đà Lạt (cộng vài điểm ở thành
phố khác). Các repository mẫu của explore, events, marketplace, search, map...
đều đọc từ đây nên id, tên và ảnh khớp nhau giữa các màn hình — ví dụ một địa
điểm đã lưu ở màn Khám phá thì pin trên bản đồ tra đúng địa điểm đó.

**LocalDemoStore** (`lib/core/storage/local_demo_store.dart`) là kho lưu dữ
liệu người dùng tạo ngay trên máy, dùng SharedPreferences với các key tiền tố
`tp_v1_`:

| Key | Nội dung |
|---|---|
| `tp_v1_trips` | Chuyến đi người dùng tạo (kèm lịch trình, chi tiêu) |
| `tp_v1_posts` | Bài đăng người dùng viết |
| `tp_v1_reviews` | Đánh giá địa điểm |
| `tp_v1_saved` | Địa điểm, quán ăn đã lưu |
| `tp_v1_messages` | Tin nhắn chat, gồm nhóm chat theo chuyến |
| `tp_v1_memories` | Kỷ niệm chuyến đi (ảnh, checklist ghi chú) |
| `tp_v1_bookings` | Đơn cũ đã lưu trên máy, Ví đọc để hiện lịch sử giao dịch |
| `tp_v1_notifications_read` | Trạng thái đã đọc thông báo |

Quy ước id: dữ liệu mẫu có id bắt đầu bằng `seed_...` và nằm sẵn trong code;
dữ liệu người dùng tạo có id `usr_...` do LocalDemoStore sinh và được lưu dạng
JSON. Khi người dùng xóa một mục mẫu, app chỉ ghi id của nó vào danh sách ẩn
chứ không sửa dữ liệu mẫu gốc. Ảnh người dùng chọn được copy thành file thật
trong thư mục `user_media/` của app, JSON chỉ giữ đường dẫn tương đối cho nhẹ.

Nút **Đặt lại dữ liệu demo** trong Cài đặt xóa mọi key bắt đầu bằng `tp_v1_`,
đưa app về trạng thái mẫu ban đầu.

## 4. Luồng dữ liệu local-first

```
Màn hình (presentation)
   │  đọc trạng thái, gọi hành động
   ▼
Provider / Notifier (application, Riverpod)
   │  gọi repository
   ▼
Repository (data)
   ├── MockCatalog — dữ liệu mẫu đóng gói trong app (3 thành phố)
   ├── LocalDemoStore — dữ liệu người dùng tạo, JSON trong SharedPreferences
   └── DioClient — lớp HTTP tách riêng trong core/network
```

- Repository là điểm duy nhất biết dữ liệu đến từ đâu. Màn hình và provider
  chỉ làm việc với model của module.
- Luồng đọc: repository lấy dữ liệu mẫu từ MockCatalog (hoặc dữ liệu mẫu của
  module), ghép với dữ liệu người dùng trong LocalDemoStore, lọc bỏ các mục
  mẫu đã bị ẩn, rồi trả danh sách hoàn chỉnh cho provider. Nhờ vậy bài đăng
  vừa viết hiện ngay trên bảng tin, chuyến vừa tạo hiện trong danh sách
  chuyến, đơn vừa đặt hiện ở "Đơn đặt của tôi" và trong lịch sử ví.
- Luồng ghi: mọi thao tác tạo/sửa/xóa của người dùng (tạo chuyến, thêm chi
  tiêu, đăng bài, lưu quán, đánh giá, nhắn tin, đặt chỗ, ghim tỉnh, tick
  checklist...) ghi vào LocalDemoStore rồi provider đọc lại để cập nhật giao
  diện. Không có bước chờ mạng nên thao tác phản hồi ngay.
- Trợ lý Grunt là trường hợp đặc biệt: mặc định trả lời bằng bộ phản hồi local
  trong app. Khi chạy app với đủ 3 cấu hình `--dart-define=AI_API_KEY`,
  `AI_BASE_URL`, `AI_MODEL` (đọc qua `EnvConfig` trong `core/config`), Grunt
  gọi API AI thật; thiếu cấu hình hoặc gọi lỗi thì tự quay về phản hồi local.
  Khóa API không nằm trong mã nguồn.
- Tile bản đồ tải từ OpenStreetMap nên nền bản đồ cần mạng; pin địa điểm và
  sheet "Đã lưu" vẫn lấy từ MockCatalog + LocalDemoStore như các màn khác.
- Trạng thái đăng nhập lưu bằng `flutter_secure_storage`. Đăng nhập demo một
  chạm vào hồ sơ Công Tùng (`@congtung.di`, mã mời `TP-CONGTUNG`) với bài đăng
  và chuyến đi mẫu có sẵn.

## 5. Điều hướng

Điều hướng bằng `go_router`. Bốn tab chính nằm trong một khung điều hướng
chung (thanh viên thuốc nổi, nút cộng ở giữa): Trang chủ (bảng tin), Bản đồ,
Chat, Hồ sơ. Các màn còn lại mở dạng trang đẩy lên trên khung. Route được khai
báo theo nhóm tính năng trong `core/router/`, mỗi nhóm một file (ví dụ
`trip_routes.dart`, `events_routes.dart`, `chat_routes.dart`), ghép lại ở
router chính `app_router.dart`. Deep link từ liên kết chia sẻ được phân tích ở
`core/deeplink` rồi chuyển thành route tương ứng.

Nhóm route chính:

| Nhóm | Route tiêu biểu | Nội dung |
|---|---|---|
| Khởi động, tài khoản | `/splash`, `/onboarding`, `/auth` | Màn chào, giới thiệu, đăng nhập |
| Trang chủ, bảng tin | `/home`, `/home/post/:id` | Bảng tin, chi tiết bài đăng |
| Bản đồ, khám phá | `/map`, `/map/explore`, `/place/:id`, `/food/:id`, `/foods` | Bản đồ, khám phá theo thành phố, chi tiết địa điểm và quán ăn, danh sách quán |
| Chuyến đi | `/trips`, `/trips/create`, `/trips/join`, `/trips/:id`, `/shared-trip/:id`, `/ai-trip` | Danh sách, tạo 4 bước, tham gia bằng mã, chi tiết, chuyến công khai, gợi ý lộ trình |
| Chi tiêu, ví | `/budget/add`, `/trips/:id/settlement`, `/wallet` | Thêm chi tiêu, quyết toán chia tiền, ví |
| Gợi ý | `/events`, `/marketplace` | Sự kiện, tour, lưu trú và sản phẩm để tham khảo, không đặt chỗ |
| Check-in, thử thách | `/checkin`, `/camera`, `/quests`, `/quests/ar`, `/quests/builder` | Check-in, camera, thử thách QR |
| Chat | `/chat`, `/chat/:id` | Hộp thư, cuộc trò chuyện (gồm trợ lý Grunt và nhóm chat theo chuyến) |
| Hồ sơ, cài đặt | `/profile`, `/profile/settings`, `/users/:id` | Hồ sơ của mình, cài đặt, hồ sơ người khác |
| Khám phá thêm | `/events`, `/marketplace`, `/search`, `/saved-collections`, `/notifications`, `/passport` | Sự kiện, chợ du lịch, tìm kiếm, đã lưu, thông báo, passport |
| Kỷ niệm, xuất file | `/lookback`, `/travel-book`, `/trips/:id/export`, `/photos` | Kỷ niệm chuyến đi, sổ tay du lịch, xuất PDF, xem ảnh |
| Khác | `/stars`, `/subscription`, `/partner`, `/contributions`, `/tracker`, `/social-location`, `/my-reports`, `/admin/places`, `/app-update` | Sao thưởng, gói đăng ký, đối tác, đóng góp, theo dõi vị trí, chia sẻ vị trí, báo cáo, quản trị địa điểm, cập nhật app |

## 6. Danh sách module trong `lib/features/` (38 module)

**Khởi động và tài khoản**

- `onboarding` — màn chào, giới thiệu app.
- `auth` — đăng nhập, đăng nhập demo một chạm.

**Bảng tin và khám phá**

- `feed` — bảng tin trang chủ, bài đăng, soạn bài khung ảnh 4:5, chi tiết bài.
- `home` — các mục gợi ý hiển thị trên trang chủ.
- `explore` — khám phá theo thành phố, chi tiết địa điểm/quán ăn, ăn đêm,
  đánh giá địa điểm; chứa MockCatalog.
- `map` — bản đồ, pin địa điểm đã lưu, sheet thông tin và sheet "Đã lưu".
- `routes` — lộ trình theo ngày hiển thị trên bản đồ.
- `search` — tìm kiếm địa điểm, món ăn, chuyến đi, người dùng; lịch sử tìm kiếm.
- `saved_items` — bộ sưu tập địa điểm, quán ăn đã lưu.
- `goong` — gợi ý địa chỉ, hỗ trợ tìm đường.

**Chuyến đi và chi tiêu**

- `trip_detail` — tạo chuyến 4 bước, chi tiết chuyến (lịch trình theo ngày,
  thành viên, chi tiêu, kỷ niệm), chuyến công khai, gợi ý lộ trình.
- `trips` — dữ liệu và logic danh sách chuyến, chuyến công khai.
- `budget` — chi tiêu trong chuyến, quét hóa đơn, quy đổi tiền tệ, quyết toán
  chia tiền, ví và biểu đồ chi tiêu.
- `memories` — kỷ niệm chuyến đi: ảnh và checklist ghi chú lưu trên máy.
- `trip_lookback` — xem lại chuyến đi đã qua.
- `travel_book` — sổ tay du lịch dạng PDF.
- `itinerary_export` — xuất lịch trình ra PDF để chia sẻ.
- `tracker` — theo dõi vị trí trong chuyến đi.
- `social_location_share` — chia sẻ vị trí với bạn bè.

**Đặt chỗ và thương mại**

- `booking` — lớp dữ liệu đơn cũ đã lưu trên máy, chỉ còn phục vụ lịch sử
  giao dịch trong Ví; ứng dụng không còn màn hình đặt chỗ.
- `events` — sự kiện và gặp gỡ: danh sách, tạo sự kiện, đăng ký tham gia.
- `marketplace` — gợi ý sản phẩm và hoạt động du lịch để tham khảo,
  nhắn tin với người bán.
- `partner` — phía đối tác cung cấp dịch vụ.
- `subscription` — gói đăng ký.

**Trải nghiệm và thành tích**

- `checkin` — màn check-in tại địa điểm bằng camera trong app.
- `checkins` — dữ liệu và logic check-in.
- `quest` — thử thách, quét QR hoàn thành nhiệm vụ, tạo thử thách.
- `stars` — sao thưởng tích lũy.
- `passport` — bản đồ 3 miền, ghim tỉnh đã đến, 12 huy hiệu thành tích.

**Cộng đồng và cá nhân**

- `chat` — hộp thư, cuộc trò chuyện, nhóm chat theo chuyến lưu trên máy.
- `assistant` — trợ lý chat Grunt (phản hồi local, API AI tùy chọn).
- `profile` — hồ sơ cá nhân travel blogger, hồ sơ người khác, theo dõi, cài
  đặt (chế độ tối, ngôn ngữ Việt/Anh, giới thiệu bạn bè, đặt lại dữ liệu demo).
- `notifications` — thông báo, huy hiệu chưa đọc, trạng thái đã đọc lưu trên máy.
- `contribution` — đóng góp địa điểm, nội dung.
- `moderation` — báo cáo vi phạm của tôi.
- `admin_places` — quản trị địa điểm (tài khoản quản trị).
- `home_widget` — widget màn hình chính Android.
- `app_update` — kiểm tra cập nhật app.

Hồ sơ cá nhân theo hướng travel blogger: ảnh bìa, avatar, thống kê bài đăng /
chuyến đi / tỉnh đã đi / người theo dõi, các tab Bài đăng, Chuyến đi, Đã lưu,
Đánh giá. Đăng bài đi qua nút Viết bài ở hồ sơ; bài đăng xong hiện trên bảng
tin và tab Bài đăng. Giới thiệu bạn bè nằm trong Cài đặt.

## 7. Theme, ngôn ngữ, trạng thái

- Theme sáng/tối định nghĩa ở `core/theme`, chuyển trong Cài đặt và được nhớ
  lại. Màu và độ tương phản giữ dễ đọc ở cả hai chế độ, ảnh không bị ám màu.
- Chuỗi giao diện tập trung ở `core/localization`, chuyển Việt/Anh trong Cài
  đặt; tiền tệ luôn là VND.
- Trạng thái toàn app (theme, ngôn ngữ, đăng nhập, kết nối mạng) là provider
  ở `core/`; trạng thái từng tính năng nằm trong lớp `application` của module
  đó. Widget chỉ đọc provider và gọi hành động, không giữ logic dữ liệu.

## 8. Kiểm thử

Thư mục `test/` chứa kiểm thử widget và logic theo từng tính năng (bảng tin,
khám phá, tạo chuyến và chi tiêu, đặt chỗ, check-in, hồ sơ và cài đặt, tìm
kiếm, thông báo, chat, chợ du lịch, passport...), chạy bằng `flutter test`.
Kiểm tra tĩnh bằng `flutter analyze`.

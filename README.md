# TravelPlanner

TravelPlanner là app du lịch mình viết bằng Flutter. Ý tưởng đơn giản thôi:
khi chuẩn bị đi chơi, mình thường phải mở nhiều chỗ khác nhau — một chỗ xem
địa điểm, một chỗ xem quán ăn, một chỗ ghi lịch trình, rồi lại nhắn tin nhóm
để chia tiền. App này gom mấy việc đó vào một nơi: khám phá địa điểm và quán
ngon theo thành phố, lên lịch trình cho chuyến đi, ghi chi tiêu, và chia sẻ
lại hành trình của mình với mọi người.

App chạy được ngay sau khi cài, không cần dựng server. Dữ liệu mẫu (địa điểm,
quán ăn, sự kiện, tour, khách sạn, bài đăng, chuyến đi của người khác) đã có
sẵn trong app, tập trung ở 3 thành phố Hà Nội, Huế và Đà Lạt. Dữ liệu bạn tự
tạo — chuyến đi, bài đăng, chi tiêu, mục đã lưu, đánh giá... — được lưu ngay
trên máy, tắt app mở lại vẫn còn. Trợ lý chat trong app tên là **Grunt**, một
chú mèo trắng đen.

## Tính năng đã hoàn thiện

| Nhóm | Tính năng |
|---|---|
| Bảng tin | Xem bài đăng và chuyến đi công khai của người khác, mở chi tiết chuyến của họ và bấm "Dùng lịch trình này" để tạo chuyến của mình từ lịch trình đó |
| Khám phá | Địa điểm, quán ăn và đặc sản theo thành phố (Hà Nội / Huế / Đà Lạt); chi tiết địa điểm và quán với ảnh, mô tả, đánh giá, tour liên quan; lưu quán, thêm địa điểm vào chuyến đi |
| Ăn uống | Danh sách quán ăn, lối tắt ăn đêm / đi uống, lọc theo thành phố |
| Bản đồ | Pin các địa điểm đã lưu, chạm pin để xem thông tin, sheet "Đã lưu" gom những chỗ muốn đi |
| Tạo chuyến đi | Tạo chuyến 4 bước (điểm đến, ngày đi, ngân sách...), lịch trình được sinh theo từng ngày và lưu trên máy; tham gia chuyến của bạn bè bằng mã mời |
| Gợi ý lộ trình | Nhập thành phố, số ngày, sở thích và ngân sách để nhận gợi ý lịch trình theo ngày |
| Chi tiêu | Thêm chi tiêu trong chuyến, tổng chi tự cộng lại; quét hóa đơn rồi sửa lại thông tin trước khi lưu; quy đổi tiền tệ; quyết toán chia tiền nhóm |
| Sự kiện, tour, khách sạn, chợ du lịch | Xem và đặt chỗ giả lập, nhận mã đơn dạng `TP-EVT` / `TP-TUR` / `TP-HTL` / `TP-ORD` kèm mã QR, xem lại ở mục "Đơn đặt của tôi" |
| Trợ lý Grunt | Chat hỏi gợi ý lịch trình, quán ngon, mẹo chuẩn bị; trả lời bằng nội dung có sẵn trong app, hoặc gọi API AI thật nếu bạn tự cấu hình khóa (xem mục Cách chạy) |
| Nhóm chat theo chuyến | Mỗi chuyến đi chung có phòng chat riêng, tin nhắn lưu trên máy |
| Đăng bài | Soạn bài kiểu mạng xã hội, ảnh trong khung 4:5; bài đăng xong hiện trên bảng tin và trang cá nhân |
| Hồ sơ | Trang cá nhân phong cách travel blogger, xem hồ sơ người khác và theo dõi họ |
| Tìm kiếm | Tìm địa điểm, món ăn, chuyến đi và người dùng; có lịch sử tìm kiếm |
| Thông báo | Danh sách thông báo có nội dung, huy hiệu số chưa đọc, trạng thái đã đọc được lưu lại |
| Đánh giá địa điểm | Chấm sao và viết đánh giá, lưu trên máy |
| Passport | Bản đồ 3 miền, ghim các tỉnh đã đến và 12 huy hiệu thành tích |
| Ví | Lịch sử giao dịch và biểu đồ chi tiêu |
| Kỷ niệm chuyến đi | Lưu ảnh và checklist ghi chú cho từng chuyến |
| Check-in, thử thách | Check-in bằng camera trong app, thử thách quét mã QR nhận sao thưởng |
| Cài đặt | Chế độ tối, chuyển ngôn ngữ Việt/Anh, giới thiệu bạn bè bằng mã mời, đặt lại dữ liệu demo |

## Công nghệ

- **Flutter / Dart** — giao diện, font Be Vietnam Pro đóng gói sẵn trong app.
- **flutter_riverpod** — quản lý trạng thái.
- **go_router** — điều hướng theo route, khung 4 tab chính.
- **flutter_map + latlong2** — bản đồ dùng tile OpenStreetMap.
- **shared_preferences** — lưu dữ liệu người dùng tạo ngay trên máy;
  **flutter_secure_storage** — lưu thông tin đăng nhập.
- **qr_flutter** — tạo mã QR cho đơn đặt, mã mời; **mobile_scanner** — quét
  mã QR cho thử thách.
- **camera / image_picker** — chụp và chọn ảnh check-in, đăng bài, kỷ niệm.
- **cached_network_image** — tải và đệm ảnh mạng; **dio** — lớp gọi HTTP.
- **geolocator** — định vị; **pdf / share_plus / path_provider** — xuất và
  chia sẻ lịch trình, sổ tay du lịch dạng PDF.
- **connectivity_plus** — theo dõi trạng thái mạng; **app_links** và
  **receive_sharing_intent** — mở app từ liên kết chia sẻ; **home_widget** —
  widget màn hình chính Android; **package_info_plus** — thông tin phiên bản.

Danh sách đầy đủ nằm trong `pubspec.yaml`.

## Kiến trúc và cấu trúc thư mục

App tổ chức theo Clean Architecture chia theo tính năng (feature-first): mỗi
tính năng là một thư mục trong `lib/features/`, bên trong tách 3 lớp
`presentation` (màn hình, widget), `application` (provider Riverpod, logic
điều phối) và `data` (model, repository). Phần dùng chung toàn app nằm ở
`lib/core/`, widget dùng chung ở `lib/shared/`. Giao diện không tự lấy dữ
liệu mà đi qua provider và repository, nên nguồn dữ liệu thay đổi không kéo
theo việc sửa màn hình.

```
lib/
  main.dart            Điểm khởi động app
  core/                Phần dùng chung toàn app
    config/            Cấu hình qua --dart-define (API, khóa AI)
    router/            Khai báo route (go_router), khung 4 tab
    theme/             Màu sắc, theme sáng/tối
    localization/      Chuỗi giao diện Việt/Anh
    network/           Lớp gọi HTTP (dio)
    storage/           Lưu trữ trên máy (LocalDemoStore, secure storage)
    offline/           Theo dõi trạng thái mạng
    deeplink/          Mở app từ liên kết chia sẻ
    files/             Xử lý file
    realtime/          Kênh cập nhật thời gian thực
  features/            38 module tính năng, mỗi module 3 lớp:
    <tính-năng>/
      presentation/    Màn hình và widget của tính năng
      application/     Provider Riverpod, logic điều phối
      data/            Model và repository
  shared/widgets/      Widget dùng chung (ảnh, toast, xem ảnh, Grunt...)
assets/
  images/              Ảnh địa điểm, món ăn, người dùng, bài đăng
  fonts/               Font Be Vietnam Pro
test/                  Kiểm thử tự động
```

Chi tiết kiến trúc, luồng dữ liệu và danh sách từng module xem ở
`ARCHITECTURE.md`.

## Cách chạy

Cần cài Flutter SDK trước. Sau đó:

```bash
flutter pub get
flutter run
```

Chạy như vậy là dùng được ngay với dữ liệu mẫu trong app, không cần cấu hình
thêm và không cần server.

Nếu muốn Grunt chat bằng API AI thật, truyền cấu hình lúc chạy qua
`--dart-define` (khóa không nằm trong mã nguồn):

```bash
flutter run \
  --dart-define=AI_API_KEY=<khóa-của-bạn> \
  --dart-define=AI_BASE_URL=<địa-chỉ-api> \
  --dart-define=AI_MODEL=<tên-model>
```

Cần đủ cả 3 giá trị thì app mới gọi API thật. Thiếu bất kỳ giá trị nào, hoặc
API gọi lỗi, Grunt tự chuyển về bộ phản hồi có sẵn trong app nên vẫn trả lời
được các câu hỏi du lịch thường gặp.

Chạy kiểm thử:

```bash
flutter test
```

## Tài khoản demo

Ở màn đăng nhập, chọn đăng nhập demo một chạm là vào thẳng tài khoản
**Công Tùng** (`@congtung.di`, mã mời `TP-CONGTUNG`). Tài khoản này đã có sẵn
hồ sơ, bài đăng và chuyến đi mẫu để xem thử mọi tính năng mà không cần tự tạo
dữ liệu từ đầu.

## Một vài ghi chú

- Dữ liệu trong app là dữ liệu mẫu chạy offline: địa điểm, quán ăn, sự kiện,
  tour, khách sạn và bài đăng đều đóng gói sẵn, chủ yếu ở Hà Nội, Huế, Đà Lạt.
  Đặt chỗ trong app là đặt giả lập để xem luồng, không có giao dịch thật.
- Riêng tile bản đồ được tải từ OpenStreetMap nên phần bản đồ cần có mạng mới
  hiện nền đường phố; các pin địa điểm vẫn là dữ liệu trong app.
- Dữ liệu bạn tạo được lưu trên máy. Muốn quay về trạng thái ban đầu, vào
  **Cài đặt → Đặt lại dữ liệu demo**.

## Giấy phép

MIT — xem file `LICENSE`.

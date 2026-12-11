# TravelPlanner

TravelPlanner là app du lịch mình làm bằng Flutter, hướng tới người trẻ thích đi
chơi trong nước: khám phá địa điểm và quán ngon theo thành phố, lên lịch trình
cho chuyến đi, rủ bạn bè đi cùng rồi chia tiền cho đỡ đau đầu, và chia sẻ lại
hành trình của mình với mọi người.

App chạy được ngay sau khi cài, không cần dựng server: dữ liệu địa điểm, quán
ăn, chuyến đi mẫu đã có sẵn trong app (Hà Nội, Huế, Đà Lạt là chính, thêm một
số thành phố khác), còn dữ liệu bạn tự tạo như chuyến đi, bài đăng, mục đã lưu
thì được lưu ngay trên máy. Trợ lý chat trong app tên là **Grunt**.

## Tính năng chính

**Khám phá**

- Trang chủ dạng bảng tin: xem bài đăng, chuyến đi công khai của người khác,
  bấm vào xem chi tiết lịch trình của họ.
- Khám phá theo thành phố: địa điểm tham quan, đặc sản và quán ăn, hoạt động
  và tour quanh điểm đến, lối tắt Ăn đêm / Đi uống.
- Chi tiết địa điểm và quán ăn: ảnh, mô tả, đánh giá, tour và hoạt động liên
  quan, nút lưu lại và thêm vào chuyến đi của mình.
- Bản đồ xem các điểm đến xung quanh, chạm vào pin để mở thông tin địa điểm.
- Tìm kiếm địa điểm, món ăn, chuyến đi và người dùng; mục Đã lưu để gom những
  chỗ muốn đi sau.
- Sự kiện và gặp gỡ: xem danh sách, tạo sự kiện, đăng ký tham gia.
- Chợ du lịch (marketplace): xem sản phẩm và hoạt động, thêm vào giỏ, thanh
  toán và nhắn tin với người bán.

**Lên kế hoạch chuyến đi**

- Tạo lịch trình theo từng bước: chọn điểm đến, ngày đi, ngân sách; hoặc
  tham gia chuyến của bạn bè bằng mã mời.
- Gợi ý lịch trình tự động: nhập điểm đến và sở thích, Grunt gợi ý lịch trình
  từng ngày để bạn chỉnh lại.
- Chi tiết chuyến đi gồm lịch trình theo ngày, thành viên, chi tiêu và kỷ
  niệm; xuất lịch trình ra file PDF để chia sẻ.
- Thêm chi tiêu trong chuyến, chia tiền nhóm và xem ai nợ ai bao nhiêu ở màn
  quyết toán; ví hiển thị số sao tích lũy và các khoản cần thanh toán.

**Trải nghiệm trong chuyến**

- Check-in tại địa điểm bằng camera trong app, nhận sao thưởng.
- Thử thách (quest) quét mã QR để hoàn thành nhiệm vụ và nhận thưởng.
- Passport du lịch: ghi dấu các tỉnh đã đến, xem tiến độ khám phá Việt Nam.
- Kỷ niệm chuyến đi: xem lại ảnh và ghi chú của chuyến đã qua; tạo sổ tay du
  lịch (travel book) dạng PDF.

**Cộng đồng và cá nhân**

- Hồ sơ cá nhân: bài đăng, chuyến đi, mục đã lưu; viết bài chia sẻ chuyến đi
  kèm ảnh, hiện trên bảng tin và trang cá nhân.
- Xem hồ sơ người dùng khác, theo dõi và nhắn tin; hộp thư chat gồm chat với
  bạn bè và trợ lý Grunt để hỏi gợi ý lịch trình, quán ngon, mẹo chuẩn bị.
- Thông báo về lời mời chuyến đi, nhắc lịch trình và tương tác bài đăng.
- Cài đặt: chế độ sáng/tối, ngôn ngữ giao diện, giới thiệu bạn bè bằng mã mời.

## Công nghệ

- **Flutter / Dart** — giao diện đa nền tảng, font Be Vietnam Pro.
- **Riverpod** — quản lý trạng thái; **go_router** — điều hướng theo route.
- **flutter_map + OpenStreetMap** — bản đồ, không cần khóa API.
- **shared_preferences** — lưu dữ liệu người dùng tạo ngay trên máy;
  **flutter_secure_storage** — lưu thông tin đăng nhập an toàn.
- **dio** — lớp gọi HTTP khi nối với máy chủ; **cached_network_image** — tải và
  đệm ảnh mạng.
- **camera / image_picker** — chụp và chọn ảnh check-in, đăng bài;
  **mobile_scanner / qr_flutter** — quét và tạo mã QR cho thử thách, mã mời.
- **geolocator** — định vị; **pdf / share_plus** — xuất và chia sẻ lịch trình,
  sổ tay du lịch; **connectivity_plus** — theo dõi trạng thái mạng.

## Cấu trúc thư mục

```
lib/
  main.dart            Điểm khởi động app
  core/                Phần dùng chung toàn app
    config/            Cấu hình môi trường, địa chỉ máy chủ
    router/            Khai báo route (go_router), khung điều hướng chính
    theme/             Màu sắc, theme sáng/tối
    localization/      Chuỗi giao diện đa ngôn ngữ
    network/           Lớp gọi HTTP
    storage/           Lưu trữ cục bộ và lưu trữ an toàn
    offline/           Banner và hàng đợi khi mất mạng
    deeplink/          Mở app từ liên kết chia sẻ
  features/            Mỗi tính năng một thư mục, chia 3 lớp:
    <tính-năng>/
      presentation/    Màn hình và widget của tính năng
      application/     Provider Riverpod, logic điều phối
      data/            Model và repository lấy/lưu dữ liệu
  shared/widgets/      Widget dùng chung (ảnh, toast, xem ảnh, Grunt...)
assets/
  images/              Ảnh địa điểm, món ăn, người dùng, bài đăng
  fonts/               Font Be Vietnam Pro
test/                  Kiểm thử tự động
```

Các module tính năng chính: `feed` (bảng tin), `explore` (khám phá),
`map` (bản đồ), `trip_detail` và `trips` (chuyến đi), `budget` (chi tiêu, ví),
`checkin` và `quest` (check-in, thử thách), `chat` và `assistant` (chat, trợ
lý Grunt), `profile` (hồ sơ, cài đặt), `passport`, `events`, `marketplace`,
`search`, `notifications`, `saved_items`, `auth` và `onboarding`. Chi tiết
kiến trúc xem ở `ARCHITECTURE.md`.

## Cách chạy

Cần cài Flutter SDK trước. Sau đó:

```bash
flutter pub get
flutter run
```

Chạy như trên là dùng được ngay với dữ liệu có sẵn trong app, không cần cấu
hình thêm.

Nếu muốn bật chat AI thật cho Grunt, truyền khóa API lúc chạy qua
`--dart-define` (khóa không nằm trong mã nguồn):

```bash
flutter run --dart-define=CHAT_API_KEY=<khóa-của-bạn>
```

Không truyền khóa thì Grunt vẫn trả lời được các câu hỏi du lịch thường gặp
bằng nội dung có sẵn trong app.

Chạy kiểm thử:

```bash
flutter analyze
flutter test
```

## Tài khoản demo

Mở app, ở màn đăng nhập chọn đăng nhập demo một chạm, hoặc nhập:

- Tài khoản: `tung`
- Mật khẩu: `demo1234`

Cả hai cách đều vào tài khoản demo **Công Tùng** (`@congtung.di`, mã mời
`TP-CONGTUNG`). Tài khoản này đã có sẵn hồ sơ, bài đăng và chuyến đi mẫu để
xem thử mọi tính năng mà không cần tự tạo dữ liệu.

## Hướng phát triển

- Hồ sơ cá nhân phong cách travel blogger: ảnh bìa, thống kê bài đăng / chuyến
  đi / tỉnh đã đi / người theo dõi, lưới ảnh bài đăng.
- Soạn bài gọn kiểu mạng xã hội: ảnh đính kèm trong khung cố định, vuốt ngang
  xem nhiều ảnh, gắn địa điểm và chuyến đi.
- Luồng ăn uống, ăn đêm và sự kiện đầy đủ hơn: lọc theo loại/khu vực, đặt vé
  và nhận mã xác nhận; thêm đặt tour, đặt phòng khách sạn.
- Đề xuất lộ trình theo ngày chi tiết hơn theo sở thích và ngân sách, lưu
  thẳng thành chuyến đi.
- Bản đồ hiển thị địa điểm đã lưu, chạm để bay tới pin và mở chi tiết.
- Nhóm chat riêng cho từng chuyến đi chung; chat Grunt thông minh hơn khi có
  khóa API.
- Passport với bản đồ tô màu tỉnh đã đi và huy hiệu thành tích; đánh giá địa
  điểm chấm sao lưu trên máy; ví có lịch sử giao dịch đầy đủ.
- Hoàn thiện chế độ tối và chuyển ngôn ngữ Việt/Anh trên mọi màn hình.
- Nối máy chủ thật để đồng bộ dữ liệu giữa các thiết bị, đăng nhập bằng tài
  khoản thật và nhận thông báo đẩy.

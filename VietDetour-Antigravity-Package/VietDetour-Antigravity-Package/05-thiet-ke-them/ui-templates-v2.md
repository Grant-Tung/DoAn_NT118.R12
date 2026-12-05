# UI/UX Template, Repo & App MIỄN PHÍ — đợt 2 (bổ sung cho đặc tả mục 15)

Ngày tìm: 05/12/2026. File này CHỈ ghi nguồn MỚI, không lặp lại đợt 1.
Đợt 1 đã có trong `ui-resources-web-sweep.md`, `ui-resources-fluttertemplates.md`,
`ui-resources-uiverse.md`, `ui-resources-dribbble.md` và đặc tả mục 15.

## 0. Quy tắc & ký hiệu

- **CHỈ miễn phí:** MIT / Apache-2.0 / BSD / ISC / CC0, hoặc API free tier không cần key.
  Nguồn trả phí bị loại hoàn toàn, không liệt kê.
- **✅** = đã mở trang license trực tiếp và xác minh. **⚠️** = chưa đọc rõ license —
  mở link kiểm tra trước khi dùng vào app đóng.
- **AGPL-3.0 / GPL-3.0** = copyleft mạnh: CHỈ đọc tham khảo kiến trúc/luồng, KHÔNG copy
  code vào app đóng. Ghi rõ trong từng mục.
- Không copy ảnh/assets có bản quyền — chỉ tham khảo giao diện, tự vẽ/tự chụp lại.
- Số sao (★) và ngày cập nhật lấy từ kết quả tìm kiếm ngày 05/12/2026; sao có thể đã đổi.

## 0.1. Đã có ở đợt 1 — không lặp lại (để đối chiếu)

Repo: Travenor, WanderXP, trip-planner-genai, smart_trip_planner_flutter, compass-ai,
trip_planner_ollama, TREK (AGPL-3.0), Travel-Mate, Best-Flutter-UI-Templates,
flutter_ui_challenges, olayemii, justkawal/ui, Flutter-UI-Nice, iampawan (Instagram clone,
UI Kit), usman18, fluttercandies/wechat_flutter, mdanics/fluttergram, krille-chan/fluffychat,
flyerhq/flutter_chat_ui, hm21/pro_image_editor, fleaflet/flutter_map.
Package: flutter_map, mapbox_maps_flutter, google_maps_flutter, geolocator,
flutter_polyline_points, flutter_chat_ui, dash_chat_2, pro_image_editor, introduction_screen,
smooth_page_indicator, timeline_tile, table_calendar, flutter_staggered_grid_view,
flutter_rating_bar, cached_network_image, photo_view, share_plus, flutter_animate, get,
connectivity_plus, shared_preferences, image_picker, permission_handler,
flutter_local_notifications, video_player.
Tham khảo: fluttertemplates.dev, uiverse.io, dribbble, Brainy.ink, LottieFiles, Lucide,
Wanderlog, TripIt, Polarsteps, FindPenguins, Been, Splitwise/Tricount, Rome2Rio, Komoot.

---

## 1. Repo Flutter / app mã nguồn mở MỚI

### 1.1. Chia tiền nhóm (Splitwise) — nhóm mạnh nhất đợt này

Màn chi tiêu của OnDetour hiện chỉ có chia đều + quyết toán cơ bản. Nhóm này cho sẵn
luật chia nâng cao, quét hóa đơn theo món, và thuật toán tối ưu số lần chuyển khoản.

| Repo | License / sao | Có gì — dùng cho OnDetour |
|---|---|---|
| **evensies** — https://github.com/devyourown/evensies | ✅ **Apache-2.0** | App Flutter (iOS/Android/Web) + server sync Spring Boot + PostgreSQL. Offline-first, không giới hạn số chi phí/ngày. **6 cách chia:** đều (bỏ tick người vắng), số tiền chính xác, %, cổ phần (shares), điều chỉnh, **chia theo món trên hóa đơn**. Nhiều người trả, hoàn tiền, chia mặc định theo nhóm. Export/import nhóm JSON/CSV/ZIP + import CSV Splitwise. Luật chia viết 1 lần, chạy giống nhau ở cả app Dart và server Kotlin (test JSON chung trong `shared/`). **Dùng cho:** màn Thêm chi tiêu + Quyết toán của trip — lấy nguyên luật chia và flow chia theo món. |
| **Spliit** — https://github.com/spliit-app/spliit | ✅ **MIT**, ★ ~3,1k | Web app chia tiền không cần tài khoản, không quảng cáo; tự host bằng Docker. Có tính năng **quét hóa đơn tạo chi phí** (issue #23 đã làm). Stack Next.js + Prisma (không phải Flutter) nên **chỉ học luật chia + flow**, không lấy code Flutter. **Dùng cho:** đối chiếu checklist tính năng chia tiền, flow quét hóa đơn. |
| **SplitPro** — https://github.com/oss-apps/split-pro | ✅ **MIT**, ★ ~1,5k | Chia tiền bạn bè/nhóm, không giới hạn số chi phí/ngày; PWA + app iOS/Android; chia đều, %, cổ phần, số tiền chính xác, điều chỉnh. Stack TypeScript (không phải Flutter) — **chỉ học luật chia**. **Dùng cho:** đối chiếu tính năng chia tiền. |
| **Split** (yoink-labs) — https://github.com/yoink-labs/split | ✅ **MIT** | App iOS native (SwiftUI) + web + API Cloudflare Workers (D1/SQLite). Dashboard tất cả nhóm, **hóa đơn tách theo món (itemized receipts)**, bình luận/like, tìm kiếm, biểu đồ, quyết toán đa tiền tệ, sao kê từng thành viên, activity feed. Import được từ Splitwise, Splid, Settle Up, Tricount. **Dùng cho:** học flow "quét hóa đơn → tap món mình ăn → tự chia", và màn quyết toán đa tiền tệ. |
| **PeanutSplit** — https://github.com/peanutprotocol/peanutsplit | **AGPL** ⚠️ chỉ tham khảo | Chia tiền bằng link (link chính là tài khoản, không cần đăng ký). Bài học kỹ thuật quan trọng: **tiền lưu dạng chuỗi + BigInt, không bao giờ dùng float cho tiền**; chia đều thì phần dư chia theo quy tắc xác định (deterministic). **Dùng cho:** quy tắc tính tiền trong backend (tránh lỗi làm tròn 1 đồng khi chia 822.342 VND/người). |
| **abrechnung** (SFTtech) — https://github.com/SFTtech/abrechnung | ✅ mã nguồn mở (xem file LICENSE trong repo) | Web app Python FastAPI + React, ★ ~862. Theo dõi thanh toán + chia tiền nhóm, đa tiền tệ, quản lý quyền, **tự tính quyết toán**. **Dùng cho:** tham khảo logic quyết toán phía server (FastAPI — đúng stack backend MVP đang dùng). |
| **fairshare** — https://github.com/vishesh-varma/fairshare | ⚠️ chưa kiểm chứng license | App chia tiền miễn phí, thay thế Splitwise: không giới hạn số chi phí, **đa tiền tệ từ đầu**, offline-first, mỗi người xem số tiền theo tiền tệ mình chọn. Tài liệu kiến thức (`docs/knowledgebase.md`) viết rất kỹ về luật chia + mô hình quyền. Lưu ý: repo có vẻ đã chuyển stack (bản mới ghi NestJS + Expo + Next.js, bản cũ là Flutter web + Firebase) — đọc kỹ trước khi dùng. **Dùng cho:** học luật chia đa tiền tệ + mô hình quyền sửa/xóa chi phí. |

### 1.2. App du lịch / booking hoàn chỉnh (Flutter)

| Repo | License / sao | Có gì — dùng cho OnDetour |
|---|---|---|
| **Globe_Guide** — https://github.com/Mahad-Ghauri/Globe_Guide-Tour-Guide-Application | ✅ **MIT** | App du lịch Flutter: khám phá điểm đến, **thuê hướng dẫn viên**, quản lý kế hoạch du lịch, chia sẻ hành trình. Dùng Supabase + Google Maps + Provider. **Dùng cho:** màn Khám phá + thuê guide/đối tác địa phương (module partner), flow đặt guide. |
| **hotelyn** — https://github.com/enzoftware/hotelyn | ⚠️ không thấy file LICENSE trong repo — kiểm tra trước khi dùng | ★ 190, 60 fork. Nền tảng đặt khách sạn full-stack: app Flutter + dashboard web + backend Dart Frog + Supabase (PostgreSQL). Tìm khách sạn theo vị trí, gợi ý, xem phòng trống realtime, **giữ phòng ngắn hạn chống đặt trùng (hold & reservation)**, đăng nhập OTP email không mật khẩu, **design system riêng `california_ui` + catalog Widgetbook**. **Dùng cho:** màn Marketplace (khách sạn/hoạt động) — học flow giữ phòng + design system; backend Dart Frog là phương án thay FastAPI nếu muốn 1 ngôn ngữ Dart cho cả 2 đầu. |
| **Booking-App** (G1Joshi) — https://github.com/G1Joshi/Booking-App | ⚠️ chưa kiểm chứng license | App đặt khách sạn full-stack Flutter (BLoC) + Dart Frog + PostgreSQL, quản lý bằng Melos. Tìm khách sạn theo vị trí + bán kính, xem loại phòng, đặt phòng theo ngày check-in/out, đánh giá. **Dùng cho:** màn Marketplace — flow tìm + đặt + đánh giá. |
| **flutter-hotel-booking-template** — https://github.com/CrinoidTechnologies/flutter-hotel-booking-template | ⚠️ không thấy file LICENSE trong repo — kiểm tra trước khi dùng | ★ 22. Template đặt khách sạn, Clean Architecture 3 lớp, Light/Dark mode, localisation, unit + integration test. Đủ màn: Login, Signup, Dashboard, Explore, Trips, Hotels, Profile, Search, Settings. **Dùng cho:** khung màn hình Marketplace + Trips + Settings (lấy cấu trúc, tự đổi UI theo ảnh thật OnDetour). |
| **hotelino** — https://github.com/amir00462/hotelino | ⚠️ không thấy file LICENSE trong repo — kiểm tra trước khi dùng | ★ 14. App đặt khách sạn Flutter, Clean Architecture + SOLID + Provider, theo từng commit của khóa học. Danh sách khách sạn, **bản đồ tương tác có marker + tile**, xem ảnh fullscreen, logic đặt phòng + lịch. **Dùng cho:** màn Marketplace — nhất là phần bản đồ khách sạn + xem ảnh. |
| **FlutterTravel** (JideGuru) — https://github.com/JideGuru/FlutterTravel | **WTFPL** (thoáng như public domain) | App du lịch mẫu theo concept trên Uplabs, code Flutter công khai. **Dùng cho:** tham khảo UI màn Home/Khám phá kiểu concept. |
| **travel-guide_app** (Ivaskuu) — https://github.com/Ivaskuu/travel-guide_app | ⚠️ chưa kiểm chứng license | ★ 37. App hướng dẫn du lịch Flutter. **Dùng cho:** màn chi tiết địa điểm + gợi ý. |
| **travel-app** (hasanm08) — https://github.com/hasanm08/travel-app | ⚠️ chưa kiểm chứng license | ★ 33, 28 fork. App du lịch Flutter đơn giản. **Dùng cho:** tham khảo nhanh, ít code. |
| **RoadTrippers** (Naman-B-Parlecha) — https://github.com/Naman-B-Parlecha/RoadTrippers | ⚠️ license = null trên GitHub — KHÔNG dùng code khi chưa rõ license | App điều hướng du lịch Flutter: tạo tài khoản, bản đồ, tìm địa điểm, điểm đến thịnh hành, thông tin lễ hội. **Dùng cho:** chỉ tham khảo ý tưởng màn Map + lễ hội/sự kiện; không copy code. |
| **open-source-flutter-apps** (NaserElziadna) — https://github.com/NaserElziadna/open-source-flutter-apps | **CC0-1.0** (danh sách) | Danh sách app Flutter mã nguồn mở, có mục **Travel**: Flight search (Marcin Szałek), Tourism (Abdulmomen Kadum), Travel Guide (Ivascu Adrian), ShareACab, **Trovami** (app vị trí trực tiếp bằng Flutter + Firebase). **Dùng cho:** tra cứu thêm app du lịch khi cần, và Trovami cho màn Friends map (vị trí bạn bè trực tiếp). |

### 1.3. Bản đồ, giao thông, nhật ký du lịch — tham khảo kiến trúc (không phải Flutter)

| Repo / App | License / sao | Có gì — dùng cho OnDetour |
|---|---|---|
| **Organic Maps** — https://github.com/organicmaps/organicmaps | ✅ **Apache-2.0** (code app), ★ ~16k | App bản đồ offline (C++/Java/Swift, không phải Flutter): tải bản đồ theo vùng, tìm kiếm + định tuyến + ghi track khi không có mạng, bookmark, GPX import/export, chỉnh sửa OpenStreetMap ngay trong app. Không quảng cáo, không theo dõi vị trí. Lưu ý: file dữ liệu bản đồ `.mwm` theo license riêng (không phải FOSS) — chỉ học kiến trúc, không lấy file bản đồ. **Dùng cho:** thiết kế tính năng bản đồ offline của OnDetour (tải vùng Hà Nội/Đà Lạt trước khi đi, dùng khi mất mạng). |
| **OsmAnd** — https://github.com/osmandapp/OsmAnd | **GPL-3.0** ⚠️ chỉ tham khảo | ★ ~6,1k. Bản đồ offline sâu nhất: định tuyến theo loại phương tiện, track GPX sửa được, contour/terrain, lớp Mapillary, ghi hành trình, plugin thiên văn. **Dùng cho:** học màn tracker khi đi trekking/đạp xe (độ cao, địa hình) — không copy code. |
| **AdventureLog** — https://github.com/seanmorley15/AdventureLog | **GPL-3.0** ⚠️ chỉ tham khảo, ★ ~3,9k | Web app tự host (SvelteKit + Django + PostGIS, Docker 1 lệnh): ghi nhật ký nơi đã đi (địa điểm, ngày, ảnh, tag, nhiều lần thăm), **lên lịch trình nhiều ngày (bay, chỗ ở, checklist, xem lịch)**, đánh dấu quốc gia/tỉnh/thành trên bản đồ thế giới, **atlas cá nhân tự tô màu theo nơi đã đi**, nhập ảnh từ Immich, xem bản đồ 3D. **Dùng cho:** học màn Passport (bản đồ 34 tỉnh tô màu) + Travel Book + checklist — đúng 3 tính năng OnDetour đang có/thiếu. |
| **gpx.studio** — https://github.com/gpxstudio/gpx.studio | Mã nguồn mở (xem file LICENSE trong repo) | Web app chỉnh sửa file GPX (hợp nhất/cắt/ghép track, xem độ cao). **Dùng cho:** màn tracker — xuất/nhập GPX của tuyến đường đã đi, xem biểu đồ độ cao. |
| **swift_travel** — https://github.com/gaetschwartz/swift_travel | ✅ **MIT**, ★ 39 | App giao thông công cộng Flutter: tìm tuyến + xem tuyến đẹp, thời gian biểu, **gợi ý thông minh bằng AI**, thêm quốc gia của mình vào app (mở rộng qua API REST). Hỗ trợ Thụy Sĩ, Pháp. **Dùng cho:** màn di chuyển giữa các điểm trong trip (tìm đường bằng phương tiện công cộng), gợi ý tuyến. |
| **flutter-map-trip-planner** (Pragament) — https://github.com/Pragament/flutter-map-trip-planner | **AGPL-3.0** ⚠️ chỉ tham khảo | App Flutter lên kế hoạch trip bằng bản đồ: đăng nhập số điện thoại (Firebase), quản lý nhiều tuyến, xem chi tiết tuyến theo ngày/địa điểm, **nhắc lịch trip bằng local notification**. **Dùng cho:** học flow nhắc lịch trình + quản lý tuyến — không copy code. |
| **egypt-transportation-planner** (WafikSleim) — https://github.com/WafikSleim/egypt-transportation-planner | **AGPL-3.0** ⚠️ chỉ tham khảo | App Flutter + backend FastAPI trước **OpenTripPlanner** (bộ máy định tuyến giao thông công cộng mã nguồn mở): tìm kiếm → chọn điểm (danh sách + ghim bản đồ) → kết quả tuyến → chi tiết lịch trình, song ngữ, sáng/tối. **Dùng cho:** học cách nối OpenTripPlanner làm backend tìm đường xe buýt/metro cho màn di chuyển trong trip. |
| **Dawarich** — xem mô tả tại https://alternativeto.net/software/polarsteps/ | **AGPL-3.0** ⚠️ chỉ tham khảo, ★ ~9–11k | Nền tảng tự host thay Google Timeline: nhập lịch sử vị trí, bản đồ heatmap, thống kê quốc gia/thành phố/quãng đường, tự phát hiện chuyến đi. **Dùng cho:** học màn thống kê Passport/tracker (đếm tỉnh đã đi, tổng km, heatmap nơi đã đến). |

### 1.4. Danh sách tổng hợp — repo mới đợt 2

| # | Repo | License | Dùng cho màn / tính năng |
|---|---|---|---|
| 1 | evensies | Apache-2.0 ✅ | Chi tiêu trip: 6 cách chia, chia theo món, quyết toán |
| 2 | Spliit | MIT ✅ | Đối chiếu tính năng chia tiền, quét hóa đơn |
| 3 | SplitPro | MIT ✅ | Đối chiếu tính năng chia tiền |
| 4 | Split (yoink-labs) | MIT ✅ | Quyết toán đa tiền tệ, hóa đơn theo món |
| 5 | PeanutSplit | AGPL ⚠️ | Quy tắc tiền BigInt, link mời không cần tài khoản |
| 6 | abrechnung | Mở ✅ | Logic quyết toán server (FastAPI) |
| 7 | fairshare | ⚠️ | Chia tiền đa tiền tệ, mô hình quyền |
| 8 | Globe_Guide | MIT ✅ | Khám phá, thuê guide/đối tác |
| 9 | hotelyn | ⚠️ | Marketplace khách sạn, design system, giữ phòng |
| 10 | Booking-App | ⚠️ | Marketplace: tìm + đặt + đánh giá |
| 11 | flutter-hotel-booking-template | ⚠️ | Khung màn Marketplace/Trips/Settings |
| 12 | hotelino | ⚠️ | Marketplace: bản đồ khách sạn, xem ảnh |
| 13 | FlutterTravel | WTFPL | UI Home/Khám phá kiểu concept |
| 14 | travel-guide_app | ⚠️ | Chi tiết địa điểm |
| 15 | travel-app (hasanm08) | ⚠️ | Tham khảo nhanh |
| 16 | RoadTrippers | ⚠️ (null) | Chỉ tham khảo ý tưởng Map + lễ hội |
| 17 | open-source-flutter-apps | CC0 ✅ | Danh sách tra cứu, Trovami (vị trí bạn bè) |
| 18 | Organic Maps | Apache-2.0 ✅ | Kiến trúc bản đồ offline |
| 19 | OsmAnd | GPL-3.0 ⚠️ | Kiến trúc tracker trekking/địa hình |
| 20 | AdventureLog | GPL-3.0 ⚠️ | Passport atlas, Travel Book, checklist |
| 21 | gpx.studio | Mở | Xuất/nhập GPX, biểu đồ độ cao |
| 22 | swift_travel | MIT ✅ | Tìm đường phương tiện công cộng |
| 23 | flutter-map-trip-planner | AGPL-3.0 ⚠️ | Nhắc lịch trip, quản lý tuyến |
| 24 | egypt-transportation-planner | AGPL-3.0 ⚠️ | Nối OpenTripPlanner tìm đường |
| 25 | Dawarich | AGPL-3.0 ⚠️ | Thống kê Passport/tracker, heatmap |

---

## 2. Package Flutter MIỄN PHÍ theo tính năng

### 2.1. Bản đồ: gom pin (clustering) + cache tile offline — màn Map / Friends map

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **flutter_map_marker_cluster** — https://pub.dev/packages/flutter_map_marker_cluster | ✅ **BSD-3-Clause** (đã đọc trang license pub.dev) | Gom pin thành cụm kiểu Leaflet.markercluster trên flutter_map; cụm vẽ bằng widget Flutter nên tự vẽ được số đếm/bubble màu; có animation gom/tách mượt, cập nhật widget không cần build lại. Phiên bản 1.4.0 hỗ trợ flutter_map v9 (cập nhật 23/09/2025). Có fork **flutter_map_marker_cluster_2** (https://pub.dev/packages/flutter_map_marker_cluster_2) — ghi v7, dùng khi dự án nâng flutter_map lên v7. **Dùng cho:** tab Map — gom pin địa điểm/bạn bè khi zoom xa, tránh chồng pin ở Hà Nội/Đà Lạt. |
| **map_marker_cluster** — https://pub.dev/packages/map_marker_cluster | ⚠️ chưa kiểm chứng license | Gom pin **không phụ thuộc thư viện bản đồ** (dùng được với cả flutter_map lẫn Mapbox), không phụ thuộc ngoài, hỗ trợ "spiderfy" (tách các pin trùng 1 điểm thành vòng tròn), theme tùy chỉnh, cache. **Dùng cho:** tab Map — phương án thay nếu muốn đổi sang Mapbox mà không viết lại clustering. |
| **offline_tiles** — https://pub.dev/packages/offline_tiles | ✅ **BSD-3-Clause** | Cache tile bản đồ dạng MBTiles cho flutter_map: tải trước 1 vùng theo zoom, đọc thứ tự RAM → MBTiles → tile zoom thấp hơn → online → ảnh placeholder. **Dùng cho:** tính năng "Tải bản đồ offline" trước khi đi (màn Trip detail / Cài đặt). Lưu ý pháp lý: tile OpenStreetMap được dùng theo ODbL (ghi attribution), tile Mapbox/Google theo điều khoản riêng — không bulk-download tile Google/Mapbox trái phép. |
| **flutter_map_tile_caching_plus** — https://pub.dev/packages/flutter_map_tile_caching_plus | ⚠️ chưa kiểm chứng license | Fork còn được bảo trì của flutter_map_tile_caching (bản gốc của JaffaKetchup dừng ở v4.0.1 năm 2021). Tải hàng loạt 1 vùng, xem/xóa cache, báo tiến độ. **Dùng cho:** thay offline_tiles nếu muốn quản lý cache chi tiết hơn (xem dung lượng từng vùng đã tải). |

### 2.2. Camera & bộ lọc ảnh — màn camera trong app / check-in

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **my_filter_camera** — https://pub.dev/packages/my_filter_camera | ✅ **MIT** | Camera có filter **thời gian thực** khi đang quay/chụp: 13 filter, chụp ảnh JPEG và quay video MP4 đã lọc, xuất file đã lọc. Dùng CameraX/Media3/GPUImage (Android) và AVFoundation/Core Image (iOS). Yêu cầu Flutter ≥ 3.47.1, Android API 24+. **Dùng cho:** màn camera trong app của OnDetour — đúng các filter "Du lịch / Màu máy / Film / Đen" trong ảnh thật Hình 14.20. Đây là package khớp nhất với màn camera thật. |
| **photofilters** — https://pub.dev/packages/photofilters | ✅ **MIT** (431 sao GitHub, 265 likes pub.dev) | 43 bộ lọc ảnh, code Dart thuần, không cần code native — chạy được cả web. **Dùng cho:** áp filter SAU khi chụp (màn xem lại ảnh check-in/bài đăng) — nhẹ, không phụ thuộc native. Kết hợp: my_filter_camera lúc chụp + photofilters lúc sửa lại. |
| **camera_filters** — https://pub.dev/packages/camera_filters | ⚠️ chưa kiểm chứng license | Filter camera thời gian thực + vẽ/tô/chữ/emoji lên ảnh, minSdk 24. **Dùng cho:** phương án dự phòng cho my_filter_camera (thêm vẽ tay lên ảnh check-in). |

### 2.3. QR: tạo mã + quét mã — mời bạn vào trip, quest quét QR

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **qr_flutter** — https://pub.dev/packages/qr_flutter | ✅ **BSD-3-Clause** (đã đọc trang license pub.dev) | Vẽ mã QR trong widget Flutter. **Dùng cho:** màn Mời bạn vào trip — hiển thị QR của trip/link mời (deep link `onestudy.id.vn/goroute/...`). |
| **mobile_scanner** — https://pub.dev/packages/mobile_scanner | ✅ **BSD-3-Clause** (đã kiểm tra qua nhà phát hành steenbakker.dev), 2.310 likes, ~2,6 triệu lượt tải | Quét barcode/QR bằng ML Kit, dùng CameraX (Android) + AVFoundation (iOS). **Dùng cho:** quét QR mời bạn / quét QR quest (biến quest "quét QR mock" thành quét thật). |
| **qr_scanner_kit** — https://pub.dev/packages/qr_scanner_kit | ✅ **MIT** | Màn hình quét QR làm sẵn (khung ngắm, overlay) dựng trên mobile_scanner. **Dùng cho:** màn quét QR quest — không cần tự vẽ khung ngắm. |

### 2.4. Quét hóa đơn / OCR — "Quét hóa đơn" trong Thêm chi tiêu

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **receipt_recognition** — https://pub.dev/packages/receipt_recognition | ✅ **MIT** | OCR hóa đơn bằng ML Kit: tách từng món, tổng tiền, tên cửa hàng; độ chính xác 85–100%, 0,5–2 giây/khung. **Dùng cho:** nút "Quét hóa đơn" trong màn Thêm chi tiêu — chụp hóa đơn → tự điền món + tổng → chia theo món (kết hợp evensies mục 1.1). |
| **google_mlkit_text_recognition** — https://pub.dev/packages/google_mlkit_text_recognition | ✅ **MIT** (đã đọc trang license pub.dev) | OCR chữ bằng ML Kit (tiếng Latin, Trung, Devanagari, Nhật, Hàn). Lưu ý: bản gốc Google ML Kit trên pub.dev đã ngừng; **bản này là fork của flutter-ml.dev, đang được bảo trì**. **Dùng cho:** OCR nền tảng (quét hóa đơn, quét biển hiệu địa điểm, quét menu). |
| **google_mlkit_document_scanner** — https://pub.dev/packages/google_mlkit_document_scanner | ⚠️ chưa kiểm chứng license | Quét tài liệu kiểu Google Drive (tự phát hiện mép giấy, chụp, cắt) — chỉ Android, đang beta, **không cần quyền camera**. **Dùng cho:** quét hóa đơn/vé dạng tài liệu phẳng trước khi đưa vào OCR. |
| **cunning_document_scanner** — https://pub.dev/packages/cunning_document_scanner | ⚠️ chưa kiểm chứng license | Quét tài liệu Android + iOS (tự phát hiện mép + chụp nhiều trang). **Dùng cho:** phương án thay google_mlkit_document_scanner khi cần chạy cả iOS. |
| ⚠️ **learning_text_recognition** — KHÔNG dùng | — | Package cũ (0.0.2, năm 2021), đã bị thay bằng google_mlkit_text_recognition. Ghi ở đây để tránh dùng nhầm. |

### 2.5. Xuất travel book PDF — màn Kỷ niệm / Travel Book

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **pdf** — https://pub.dev/packages/pdf | ✅ **Apache-2.0** (đã đọc trang license pub.dev) | Tạo file PDF bằng Dart thuần (chữ, ảnh, bảng, trang). **Dùng cho:** xuất Travel Book của 1 trip thành PDF (ảnh + nhật ký + chi tiêu + bản đồ tuyến). |
| **printing** — https://pub.dev/packages/printing | ✅ **Apache-2.0** (đã đọc trang license pub.dev) | In/chia sẻ PDF, widget xem trước PdfPreview, hỗ trợ tạo PDF từ HTML. **Dùng cho:** nút "Chia sẻ Travel Book" — xem trước rồi gửi PDF qua Zalo/Drive/in. |

### 2.6. Widget màn hình chính (Pengoo / Glance)

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **home_widget** — https://pub.dev/packages/home_widget | ✅ **BSD-3-Clause** (Copyright 2020 Anton Borries) | Giao diện thống nhất cho widget màn hình chính: Android dùng Glance, iOS dùng WidgetKit. Cần viết thêm code native cho từng widget; iOS cần tài khoản Apple Developer trả phí để dùng App Groups. **Dùng cho:** widget Pengoo trên màn hình chính (app gốc OnDetour có widget Glance — Hình trong đặc tả) — hiển thị trip sắp tới / sao hôm nay. |

### 2.7. Định vị nền / tracker — màn Tracker, Passport

| Package | License | Có gì — dùng cho màn nào |
|---|---|---|
| **custom_background_geolocation** — https://pub.dev/packages/custom_background_geolocation | ⚠️ chưa kiểm chứng license | Định vị nền bằng code native Kotlin/Swift: lưu offline vào SQLite, đồng hồ đo km (odometer), geofencing, xuất GPX, tiết kiệm pin. **Dùng cho:** màn Tracker — ghi tuyến đường khi đi trekking/đạp xe, tự động check-in khi vào 1 địa điểm (geofence). |
| **advanced_background_locator** — https://pub.dev/packages/advanced_background_locator | ⚠️ chưa kiểm chứng license | Định vị nền qua foreground service + isolate chạy nền; có mẫu code sẵn; tác giả ghi rõ bản iOS chưa kiểm chứng kỹ. **Dùng cho:** phương án thay custom_background_geolocation nếu cần isolate Dart. |
| **geolocator_flutter** — https://pub.dev/packages/geolocator_flutter | ⚠️ chưa kiểm chứng license (package rất mới) | Định vị **không phụ thuộc thư viện ngoài**, bộ lọc Kalman chống nhiễu GPS, geofencing, xuất GPX, ít tốn pin. **Dùng cho:** phương án nhẹ cho tracker; cần kiểm chứng kỹ vì còn mới. |
| ⚠️ Lưu ý | — | `geolocator` (đợt 1) chỉ lấy vị trí 1 lần/khi mở app — **không đủ** cho tracker chạy nền. Muốn ghi tuyến đường liên tục phải dùng 1 trong 3 package trên. |

### 2.8. Bảng tổng hợp package đợt 2

| # | Package | License | Dùng cho màn / tính năng |
|---|---|---|---|
| 1 | flutter_map_marker_cluster (+ fork _2) | BSD-3-Clause ✅ | Map: gom pin |
| 2 | map_marker_cluster | ⚠️ | Map: gom pin, dùng được với Mapbox |
| 3 | offline_tiles | BSD-3-Clause ✅ | Map: cache tile offline (MBTiles) |
| 4 | flutter_map_tile_caching_plus | ⚠️ | Map: tải vùng + quản lý cache |
| 5 | my_filter_camera | MIT ✅ | Camera trong app: filter thời gian thực |
| 6 | photofilters | MIT ✅ | Sửa ảnh sau khi chụp: 43 filter |
| 7 | camera_filters | ⚠️ | Camera: filter + vẽ/chữ/emoji |
| 8 | qr_flutter | BSD-3-Clause ✅ | Mời bạn: hiện QR trip |
| 9 | mobile_scanner | BSD-3-Clause ✅ | Quét QR mời bạn / QR quest |
| 10 | qr_scanner_kit | MIT ✅ | Màn quét QR làm sẵn |
| 11 | receipt_recognition | MIT ✅ | Thêm chi tiêu: quét hóa đơn |
| 12 | google_mlkit_text_recognition | MIT ✅ | OCR nền tảng |
| 13 | google_mlkit_document_scanner | ⚠️ | Quét tài liệu phẳng (chỉ Android) |
| 14 | cunning_document_scanner | ⚠️ | Quét tài liệu (Android + iOS) |
| 15 | pdf | Apache-2.0 ✅ | Travel Book: xuất PDF |
| 16 | printing | Apache-2.0 ✅ | Travel Book: xem trước + chia sẻ/in |
| 17 | home_widget | BSD-3-Clause ✅ | Widget Pengoo màn hình chính |
| 18 | custom_background_geolocation | ⚠️ | Tracker: định vị nền, GPX |
| 19 | advanced_background_locator | ⚠️ | Tracker: định vị nền (isolate) |
| 20 | geolocator_flutter | ⚠️ | Tracker: định vị nhẹ, Kalman, GPX |

---

## 3. Tính năng HỮU ÍCH nên thêm + API miễn phí

### 3.1. API miễn phí — không cần key, không cần đăng ký

| API | Giới hạn free tier | Dùng cho |
|---|---|---|
| **Open-Meteo** — https://open-meteo.com/ | **Không cần key, không cần đăng ký.** Phi thương mại: 10.000 lượt gọi/ngày, 600 lượt/phút. Dự báo 16 ngày, dữ liệu lịch sử từ 1940. Dữ liệu theo **CC BY 4.0 (bắt buộc ghi nguồn)**; code server AGPLv3 (tự host được). | Thời tiết theo từng điểm đến trong trip (màn Trip detail + Tạo lịch trình bước 2 chọn ngày). Có thể cache theo ngày để không vượt giới hạn. Phương án dự phòng không cần key: MET Norway Locationforecast (cần gửi User-Agent), wttr.in, 7Timer!. |
| **Frankfurter** — https://frankfurter.dev/ | **Không cần key, mã nguồn mở, dùng thương mại miễn phí.** Tỷ giá ngân hàng trung ương, 219 loại tiền, cập nhật 1 lần/ngày, endpoint `api.frankfurter.dev`. | Đổi tiền trong màn Chi tiêu (trip nước ngoài: chi bằng USD/THB, xem tổng bằng VND). Lưu ý: chỉ có tỷ giá ngày, không có tỷ giá theo giờ. |

### 3.2. Tính năng nên thêm (học từ app khác) — theo màn hình OnDetour

| Tính năng | App nào có | Làm bằng gì (miễn phí) | Ghi chú |
|---|---|---|---|
| **Bản đồ offline** — tải bản đồ 1 vùng trước khi đi, dùng khi mất mạng | Organic Maps, OsmAnd, Komoot | offline_tiles / flutter_map_tile_caching_plus (mục 2.1) | Tile OSM dùng theo ODbL (ghi attribution). Không bulk-download tile Google/Mapbox. Nên giới hạn vùng tải theo trip. |
| **Chia tiền nâng cao** — 6 cách chia, chia theo món, nhiều người trả, hoàn tiền, import Splitwise | evensies, Spliit, SplitPro, Split (mục 1.1) | Repo evensies (Apache-2.0) — lấy luật chia; receipt_recognition (mục 2.4) cho quét hóa đơn | Tính năng này là điểm yếu nhất của bản Antigravity hiện tại — ưu tiên cao nhất. |
| **Tối ưu số lần chuyển khoản khi quyết toán** — gom nợ chéo thành ít lần chuyển nhất | PayUpPal (app Flutter + ASP.NET, thuật toán "smart debt-minimization"), Spliit, Split | Tự viết thuật toán rút gọn nợ (debt simplification) phía backend; tham khảo logic abrechnung (mục 1.1) | Thuật toán: nợ chéo A→B, B→C, C→A gom thành 1–2 lần chuyển. Viết test riêng cho trường hợp 3–5 người. |
| **QR mời bạn / QR check-in quest** | Nhiều app du lịch, Splitwise (mời bằng link) | qr_flutter (hiện mã) + mobile_scanner (quét) — mục 2.3 | Biến quest "quét QR mock" thành quét thật: QR của địa điểm/trip, quét xong + sao. |
| **Quét hóa đơn → tự tạo chi phí** | Spliit, Split, evensies (chia theo món) | receipt_recognition + google_mlkit_text_recognition — mục 2.4 | Chụp hóa đơn → tách món → mỗi người tick món mình ăn → tự chia. Cần màn xác nhận lại trước khi lưu (OCR sai ~5–15%). |
| **Travel Book PDF** — xuất cả trip thành sách (ảnh, nhật ký, chi tiêu, bản đồ tuyến) | Polarsteps, FindPenguins, AdventureLog, TREK (Journey addon) | pdf + printing (Apache-2.0) — mục 2.5; gpx.studio cho tuyến GPX | Chia sẻ qua Zalo/Drive. Đây là tính năng "khoe" mạnh nhất của app du lịch. |
| **Widget màn hình chính (Pengoo)** — trip sắp tới, sao hôm nay | App gốc OnDetour (widget Glance) | home_widget (BSD-3-Clause) — mục 2.6 | iOS cần Apple Developer trả phí cho App Groups; Android làm trước. |
| **Thời tiết theo điểm đến** | Wanderlog, TripIt, Hopper | Open-Meteo (không cần key) — mục 3.1 | Hiện ở màn Trip detail + bước chọn ngày khi tạo lịch trình. Cache theo ngày. |
| **Đổi tiền tệ trong chi tiêu** | Splitwise, Tricount | Frankfurter (không cần key) — mục 3.1 | Chi bằng ngoại tệ, tổng hiển thị bằng VND. Chỉ cần tỷ giá ngày là đủ. |
| **Checklist đồ mang theo** (theo trip, tick khi đã chuẩn bị) | TREK, AdventureLog, Stippl | Tự làm UI + lưu local (không cần package) | Gợi ý mẫu theo loại trip (biển/núi/cắm trại). Nhẹ, làm nhanh. |
| **Chat nhóm theo trip + bình chọn (poll)** | TREK (chat nhóm, poll, quyền theo vai trò), WhatsApp/Telegram | flutter_chat_ui / dash_chat_2 — đã có ở đợt 1 | Không lặp lại chi tiết; chỉ ghi: dùng package đợt 1 + thêm poll tự viết. |
| **Chỉnh sửa trip cộng tác realtime** | TREK (đồng bộ WebSocket) | Backend: WebSocket + version/conflict đơn giản | Việc backend, để phase sau — cần thiết kế conflict (2 người sửa cùng 1 ngày). |
| **Passport: bản đồ tỉnh/quốc gia đã đi (tô màu)** | AdventureLog (atlas tô màu), Been | Tự vẽ bằng flutter_map + dữ liệu GeoJSON tỉnh VN (OSM) | Đúng màn Passport thật của OnDetour (18/34 tỉnh). GeoJSON tỉnh VN lấy từ OpenStreetMap (ODbL). |
| **Tracker: ghi tuyến đường + thống kê (km, độ cao, heatmap)** | Dawarich, OsmAnd, Komoot, AllTrails | custom_background_geolocation / geolocator_flutter (mục 2.7) + gpx.studio (GPX) | Chạy nền tốn pin — phải có nút bật/tắt rõ ràng + cảnh báo pin. |
| **Tìm đường bằng phương tiện công cộng giữa các điểm** | swift_travel, egypt-transportation-planner + OpenTripPlanner | swift_travel (MIT) học flow; OpenTripPlanner làm backend tìm đường | OpenTripPlanner là bộ máy mã nguồn mở, cần server riêng + dữ liệu GTFS của thành phố (Hà Nội/TP.HCM có GTFS công khai hạn chế — cần kiểm chứng). |
| **AR check-in** | (hiếm app du lịch nào làm tốt) | ⚠️ **Không tìm thấy plugin Flutter AR miễn phí nào còn được bảo trì tốt trong đợt này.** Thay bằng: camera + GPS xác thực vị trí + filter (my_filter_camera / photofilters, mục 2.2) | Nếu sau này cần AR thật: viết platform channel ARCore (Android) / ARKit (iOS) — việc khó, để phase sau, cần kiểm chứng riêng. Đừng hứa AR trong bản đầu. |
| **Nhắc nhở trip / check-in hàng ngày** | TREK (nhắc lịch trip), nhiều app | flutter_local_notifications — đã có ở đợt 1 | Không lặp lại; chỉ ghi: dùng package đợt 1. |
| **Nhật ký du lịch (Travel Diary) theo ngày** | AdventureLog, Day One, Journi | Tự làm UI (timeline đã có timeline_tile ở đợt 1) | Màn Kỷ niệm của trip: ảnh + ghi chú theo ngày, xuất chung vào Travel Book PDF. |

---

## 4. Top 5 đáng dùng nhất (ưu tiên cho bản sửa Antigravity)

1. **evensies (Apache-2.0)** — app Flutter chia tiền hoàn chỉnh, offline-first, 6 cách chia + chia theo món + import Splitwise CSV. Đây là phần yếu nhất của bản hiện tại (màn Chi tiêu/Quyết toán). Lấy luật chia + flow, không cần viết lại từ đầu.
2. **Bộ 3 bản đồ: flutter_map_marker_cluster (BSD-3-Clause) + offline_tiles (BSD-3-Clause) + flutter_map_tile_caching_plus** — gom pin cho tab Map + tải bản đồ offline trước khi đi. Cả 3 đều miễn phí, license rõ ràng, gắn trực tiếp vào flutter_map đã có.
3. **receipt_recognition (MIT) + google_mlkit_text_recognition (MIT)** — nút "Quét hóa đơn" trong Thêm chi tiêu: chụp hóa đơn → tự điền món + tổng → chia theo món (kết hợp với evensies). Đúng tính năng app gốc có (ML Kit).
4. **my_filter_camera (MIT) + photofilters (MIT)** — màn camera trong app có filter thời gian thực (Du lịch/Màu máy/Film/Đen — đúng ảnh thật Hình 14.20) + sửa lại sau khi chụp. Biến màn camera từ mock thành thật.
5. **Open-Meteo + Frankfurter (không cần key, không cần đăng ký)** — thời tiết theo điểm đến + đổi tiền tệ trong chi tiêu. Dùng ngay được, không cần tạo tài khoản, không lo hết hạn key.
   - *Đáng nhắc thêm:* **pdf + printing (Apache-2.0)** cho Travel Book PDF và **home_widget (BSD-3-Clause)** cho widget Pengoo — 2 tính năng "khoe" và giữ chân người dùng.

## 5. Lưu ý license & những gì chưa kiểm chứng

- **Dùng ngay (license đã xác minh):** evensies, Spliit, SplitPro, Split, abrechnung, Globe_Guide, swift_travel, Organic Maps, flutter_map_marker_cluster, offline_tiles, my_filter_camera, photofilters, qr_flutter, mobile_scanner, qr_scanner_kit, receipt_recognition, google_mlkit_text_recognition, pdf, printing, home_widget, Open-Meteo, Frankfurter.
- **Chỉ tham khảo, không copy code:** AdventureLog (GPL-3.0), OsmAnd (GPL-3.0), PeanutSplit (AGPL-3.0), flutter-map-trip-planner (AGPL-3.0), egypt-transportation-planner (AGPL-3.0), Dawarich (AGPL-3.0).
- **Chưa kiểm chứng license — mở link kiểm tra trước khi dùng:** fairshare, hotelyn, Booking-App, flutter-hotel-booking-template, hotelino, travel-guide_app, travel-app (hasanm08), RoadTrippers (license null — không dùng code), map_marker_cluster, flutter_map_tile_caching_plus, camera_filters, google_mlkit_document_scanner, cunning_document_scanner, custom_background_geolocation, advanced_background_locator, geolocator_flutter.
- **Chưa kiểm chứng trong đợt này (ghi chú để đợt sau):** repo "SplitMoney" và "Costally" (thấy tên trên trang chủ đề expense-sharing của GitHub nhưng chưa lấy được link repo — tự tìm "SplitMoney flutter" trên GitHub); OpenSky Network (API theo dõi chuyến bay miễn phí — chưa kiểm chứng giới hạn); dữ liệu GTFS xe buýt Hà Nội/TP.HCM cho OpenTripPlanner; GeoJSON 34 tỉnh VN cho màn Passport.
- **Nguồn trả phí đã loại hoàn toàn, không liệt kê** (theo quy tắc chỉ miễn phí).
- **Không có API key/token nào trong file này.** Open-Meteo và Frankfurter không cần key.

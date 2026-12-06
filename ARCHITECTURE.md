# ARCHITECTURE.md — OnDetour (GoRoute) Flutter Rebuild

> Tài liệu rút gọn từ [VietDetour-Rebuild-Spec.docx](file:///d:/clone%20Ondetour/VietDetour-Rebuild-Spec.docx) và [VietDetour-UI-Resources-Catalog.docx](file:///d:/clone%20Ondetour/VietDetour-UI-Resources-Catalog.docx).
> Giữ nguyên tên package, module, route, endpoint, model và số liệu từ đặc tả. Chỗ nào đặc tả chưa xác định ghi rõ **"chưa chắc — cần tra docx / traffic thật"**.

---

## 1. Tổng quan & Tech Stack

- **Tên app**: OnDetour (tên code: `GoRoute`, package Dart gốc: `goroute_fe`, Android package: `app.ondetour`, phiên bản gốc: `1.0.27` / versionCode `26`).
- **Slogan**: “Đồng hành cùng bạn khám phá thế giới” (tiếng Anh trên splash: “Your travel buddy”).
- **Linh vật**: Chim cánh cụt **Pengoo** (đội nón lá, đeo ba lô cam — dùng ở splash, avatar trợ lý AI, widget).
- **Nền tảng mục tiêu**: Android trước (`minSdk 24`, `targetSdk 36`).
- **Stack cốt lõi**:
  - **Framework**: Flutter 3.x + Dart 3.x
  - **State management**: Riverpod (`flutter_riverpod`) — provider/controller theo từng feature
  - **Routing**: `go_router` (`StatefulShellRoute`, gốc dùng `3 StatefulShellBranch`, UI thực tế có 5 mục bottom nav — xem mục 5)
  - **HTTP Client**: `dio` + interceptors (auth Bearer JWT, error, response, retry, JWT refresh, offline request replay)
  - **Local Storage**: `sqflite` (offline cache), `shared_preferences`, `flutter_secure_storage` (JWT access/refresh token)
  - **Bản đồ**: `flutter_map` (BSD-3-Clause, miễn phí hoàn toàn với OpenStreetMap) hoặc `mapbox_maps_flutter` (cần token riêng qua `--dart-define` / `.env`, KHÔNG dùng token app gốc) + `geolocator`
  - **Chat**: `flutter_chat_ui` (Apache-2.0) / Team Chat template (`fluttertemplates.dev`, MIT)
  - **UI & Assets miễn phí**: Lucide icons (`flutter_lucide`, ISC), Google Fonts (`Be Vietnam Pro` / font rounded-sans tiếng Việt), Lottie (`lottie`), unDraw (MIT), Travenor (MIT, tham khảo khung), WanderXP (MIT, tham khảo Trip).
- **Màu sắc & Theme**:
  - Primary: `#10A3FE` / `#0FA2FD`
  - Accent hồng/đỏ tươi (nút `+` giữa bottom nav, chip active, nút Copy, tim — mã hex chính xác chưa trích từ binary, xem ảnh mục 13–14 docx)
  - Dark / Splash background: `#0A0F1D` / `#0A0E21`
  - Light background: `#FEFEFE` / `#FFFFFF`
  - Onboarding light blue: `#EFF9FF` / `#EDF7FE`, mid blue: `#51BDFD` / `#44B8FE` / `#38B2FD`
  - Green pin: `#0DBA66`, Mapbox blue: `#1E8CAB`
  - Hỗ trợ `lightTheme`, `darkTheme`, và theo hệ thống.

---

## 2. Cấu trúc thư mục Flutter (Clean Architecture theo Feature)

Giữ đúng cấu trúc package `goroute_fe` (1.549 file Dart trong app gốc):

```text
lib/
├── main.dart                     # Điểm vào duy nhất
├── core/                         # 19 nhóm hạ tầng dùng chung
│   ├── analytics/
│   ├── app/
│   ├── bootstrap/
│   ├── config/                   # api_config, env_config, mapbox_config
│   ├── constants/
│   ├── currency/                 # VND, USD, EUR, GBP, JPY, KRW, THB, SGD, AUD, CAD, TWD, RUB, INR
│   ├── errors/
│   ├── localization/             # 12 locale (ưu tiên vi, en trước)
│   ├── logging/
│   ├── navigation/
│   ├── network/                  # Dio client, interceptors, api_envelope
│   ├── notifications/
│   ├── offline/                  # offline_json_cache, trip_offline_store, offline_idempotency
│   ├── realtime/                 # WebSocket /v1/api/ws + trip_realtime_client
│   ├── router/                   # go_router + 12 nhóm route
│   ├── services/
│   ├── storage/
│   ├── theme/                    # lightTheme, darkTheme, theme_provider
│   └── utils/
├── shared/                       # Tầng UI & model dùng chung toàn app
│   ├── application/
│   ├── data/
│   ├── models/
│   ├── providers/
│   ├── services/
│   ├── utils/
│   └── widgets/
└── features/                     # Các feature module (mỗi feature gồm application/, data/, presentation/)
    └── <feature_name>/
        ├── application/          # Riverpod providers, controllers
        ├── data/                 # datasource (remote/mock/local), DTO, repository
        └── presentation/         # screens, widgets
```

---

## 3. Danh sách Feature Modules (Đặc tả ghi 48 module, bảng liệt kê 45 module)

> Ghi chú: Bảng trong mục 2.2 của `VietDetour-Rebuild-Spec.docx` liệt kê 45 module (còn 3 module chưa liệt kê tên — cần tra `analysis-notes.md` nếu có).

1. `trip_detail` (126 file) — Chi tiết chuyến đi: lịch trình theo ngày, hoạt động, bản đồ, thời tiết, ngân sách, thành viên, ảnh, ghi chú
2. `home` (92) — Trang chủ / bản đồ: trip sắp tới, địa điểm gần bạn, món ăn, tour công khai, tìm kiếm khu vực
3. `partner` (90) — Đối tác: onboarding listing, quản lý tổ chức/địa điểm/khách sạn/hoạt động, đơn đặt, inbox, đánh giá
4. `tracker` (77) — Ghi hành trình GPS nền, track theo ngày, địa điểm đã ghé, recap
5. `quest` (70) — Quest: trình dựng (checkpoint, câu hỏi, gợi ý) + chơi quest (hot/cold, AR, quét QR)
6. `marketplace` (62) — Chợ: khách sạn, hoạt động/tour, giỏ hàng, chat đối tác, đơn hàng, redeem
7. `profile` (60) — Hồ sơ, thống kê, rank, sao, referral, cài đặt, xóa tài khoản
8. `budget` (55) — Ngân sách: chi phí, chia tiền, quyết toán, quét hóa đơn
9. `checkin` (45) — Check-in: chọn địa điểm, chụp ảnh, caption, rating, xác thực vị trí, sao thưởng
10. `chat` (43) — Chat + trợ lý AI Pengoo
11. `feed` (41) — Feed xã hội: for-you, bạn bè, gần đây, stories, thời tiết
12. `explore` (37) — Khám phá địa điểm theo danh mục/thành phố
13. `food` (27) — Món ăn: nguyên liệu, cách ăn, biến thể vùng, địa điểm gợi ý
14. `events` (27) — Sự kiện
15. `saved_items` (26) — Mục đã lưu, collections, nearby/social
16. `trip_lookback` (24) — Nhìn lại chuyến đi
17. `collaboration` (24) — Mời thành viên, phân quyền owner/editor/viewer, mã mời, QR
18. `post` (23) — Bài đăng
19. `meetups` (23) — Gặp gỡ/hẹn nhau
20. `tour` (22) — Tour công khai: lọc, clone trip
21. `notifications` (16) — Thông báo (FCM + local)
22. `auth` (16) — Đăng nhập/đăng ký (email, Google, Apple; nút Facebook chưa rõ plugin — xem mục 10.3 docx)
23. `place_edit` (14) — Đề xuất sửa địa điểm
24. `activity_booking` (14) — Đặt hoạt động (qua Klook)
25. `review` (12) — Đánh giá địa điểm (5 khía cạnh + ảnh)
26. `onboarding` (11) — Onboarding 4 slide + legal consent
27. `contribution` (11) — Đóng góp địa điểm mới (qua link Google Maps)
28. `travel_book` (10) — Sách ảnh du lịch, xuất PDF
29. `social_location_share` (10) — Dán link mạng xã hội để tạo lịch trình/lưu địa điểm
30. `offline_mode` (10) — Chế độ offline: banner, cache, hàng đợi đồng bộ
31. `notes` (10) — Ghi chú + todo list
32. `comments` (10) — Bình luận
33. `map` (8) — Bản đồ: tìm kiếm, chỉ đường, style vệ tinh/địa hình/giao thông
34. `itinerary_export` (8) — Xuất lịch trình (PDF)
35. `passport` (6) — Hộ chiếu: tỉnh/địa điểm đã đến, stamps, timeline
36. `home_widget` (6) — Widget màn hình chính (Glance)
37. `ai_credit` (6) — AI credits
38. `subscription` (5) — Gói PRO
39. `stars` (5) — Hệ thống sao
40. `moments` (5) — Khoảnh khắc bạn bè
41. `legal` (5) — Điều khoản + quyền riêng tư
42. `geo` (5) — Địa lý: tỉnh/xã, timezone
43. `moderation` (4) — Báo cáo vi phạm
44. `app_config` (4) — Cấu hình app từ server (`/v1/api/public/configs`)
45. `app_update` (2) — Cập nhật bắt buộc/tùy chọn

---

## 4. Luồng dữ liệu (Data Flow)

```text
Presentation (Screen / Widget)
   ↓ watch / read
Application (Riverpod Provider / AsyncNotifier / Controller)
   ↓ call
Data Repository (Interface / Implementation)
   ├── RemoteDataSource (Dio + Auth/Retry/OfflineReplay Interceptors) ──► /v1/api/... (hoặc MockDataSource khi chưa có Base URL)
   ├── LocalDataSource (sqflite: offline_json_cache, trip_offline_store / shared_preferences / flutter_secure_storage)
   └── Realtime (WebSocket /v1/api/ws + trip_realtime_client)
```

- **Quy tắc API hiện tại**: Chưa có Base URL thật (`onestudy.id.vn` chỉ là giả thuyết từ deep link, chưa chứng thực). Mọi repository phải tách `DioClient` riêng và hỗ trợ chuyển đổi `MockDataSource` ↔ `RemoteDataSource` qua config mà không sửa UI.

---

## 5. Điều hướng (go_router) & 12 Nhóm Route

- **Luồng khởi động**: `Splash (#0A0F1D)` → `Onboarding (4 slide)` → `Legal Consent` → `Auth (có "Bỏ qua đăng nhập")` → `Feature Tour` → `Main Shell`.
- **Shell chính**:
  - Code static ghi: `StatefulShellRoute` với `3 StatefulShellBranch` (chưa chắc thứ tự nhánh trong code gốc — cần tra/chạy app gốc).
  - Ảnh chụp Play Store & điện thoại thật (mục 13.4, 14.6 & 14.7 docx) cho thấy **Bottom Navigation 5 mục**: `Home (nhà)` – `Map (bản đồ)` – `Nút + hồng ở giữa (đổi thành ✕ đỏ khi mở; 4 lựa chọn: Check-in, Thêm chi tiêu, Tham gia chuyến đi, Tạo lịch trình)` – `Chat (bong bóng)` – `Profile (avatar tròn)`.
- **12 nhóm route gốc** (giữ nguyên tên file router):
  1. `core_routes`: Splash, onboarding, auth, legal, app update
  2. `trip_routes`: Danh sách trip, tạo trip, chi tiết trip (6 tab), sửa ngày/điểm đến, mời thành viên
  3. `discovery_routes`: Khám phá, tìm địa điểm, chi tiết địa điểm, món ăn, tour công khai
  4. `quest_routes`: Danh sách quest, trình dựng quest, chơi quest, AR
  5. `marketplace_routes`: Chợ: khách sạn, hoạt động, giỏ hàng, đơn hàng, chat đối tác
  6. `partner_routes`: Partner onboarding, quản lý listing, đơn đặt, inbox
  7. `profile_routes`: Hồ sơ, cài đặt, sao, referral, thống kê
  8. `chat_routes`: Inbox chat, hội thoại, trợ lý AI
  9. `meetup_routes`: Sự kiện, gặp gỡ
  10. `offline_routes`: Màn hình offline, hàng đợi đồng bộ
  11. `utility_routes`: Cài đặt, legal, trợ giúp, báo cáo
  12. `post_detail_routes`: Chi tiết bài đăng / check-in
- **Deep Link**: `https://onestudy.id.vn/goroute/u/{id}` + `ACTION_SEND` (`text/*`).

---

## 6. Danh mục API Endpoints (/v1/api/...) — 192 endpoints theo nhóm

> Giữ nguyên dạng trích từ binary (kể cả các chuỗi cắt cụt `...r`). Chi tiết từng dòng xem mục 5 `VietDetour-Rebuild-Spec.docx`.

- `/activity-bookings`: `/`, `/search`, `/search/by-place`
- `/activity-orders`: ``, `/`
- `/ai-trip-generations`: `/active`, `/r`, `/stream`
- `/ai-trips`: `/eligibilityr`, `/eligibility`
- `/assistant`: `/conversation`, `/conversations`, `/conversations/`, `/mer`, `/profile`, `/proposals/r`
- `/auth`: `/google`, `/logout`, `/refreshr`, `/refresh`, `/authr`
- `/book`: `/pages/`, `/pages/{id}`
- `/book/export-docx`: `POST` — server render file `.docx` bằng python-docx rồi trả file nhị phân (KHÔNG bọc envelope). Endpoint này là **SUY LUẬN** (đặc tả không có), thêm ở Đợt 3 để xuất DOCX vì Dart không có lib docx miễn phí đáng tin; client `POST ResponseType.bytes`, Mock trả null (báo "chưa khả dụng — cần kết nối server").
- `/checkins`: ``, `/`, `/context`, `/events/`, `/feed`, `/following`, `/locations/`, `/mine`, `/places/`, `/trips/`, `/users/`, `/videos`, `/visited-wards`
- `/city-stories`: `/`, `/feed`
- `/consents`: ``, `/me`
- `/content-comments`: ``, `/`, `/count`
- `/contributions`: ``, `/`, `/check`, `/me`, `/me/places`, `/places/`
- `/devices`: `/`
- `/events`: ``, `/`, `/mine`
- `/expenses`: `/receipt-scan`, `/receipt-scan/me`
- `/feed`: `/events`, `/feedback`, `/feedback/`, `/for-your`, `/impressions`
- `/files`: `/upload-audio`, `/upload-multiple`, `/uploadr`, `/upload`
- `/following`: `/moments`, `/moments/read`
- `/foods`: ``
- `/goong`: `/autocomplete`, `/geocode`, `/place-detail`
- `/hotel-bookings`: ``, `/`
- `/location-images`: ``, `/`
- `/marketplace-cart`: ``, `/items`, `/items/`
- `/marketplace-chat`: ``, `/conversations`, `/conversations/unread-count`
- `/me`: `/ai-credits`, `/ai-credits/transactions`, `/privacy-zones`, `/quest-runs`, `/stars`, `/stars/exchange`, `/subscription`, `/tracks`
- `/meetups`: ``, `/`, `/context`, `/miner`
- `/notifications`: ``, `/`, `/devices`, `/read-all`, `/unread-count`
- `/partner`: ``, `/activities`, `/activities/media`, `/activities/orders/redeem`, `/conversations`, `/conversations/templates`, `/hotels`, `/hotels/mediar`, `/organizations`, `/places`, `/reviews`
- `/partner-onboarding`: ``, `/drafts`, `/me`
- `/passport`: ``, `/locations-map`, `/mapr`, `/timeline`, `/users/`
- `/personal-expenses`: ``, `/`
- `/place-edit-suggestions`: `/`, `/me`
- `/places`: ``, `/`, `/map-tiles`, `/search`, `/search/sub-type-counts`, `/trending`
- `/posts`: ``, `/feed`, `/following`, `/policyr`
- `/public`: `/configs`, `/events`, `/events/`, `/geo`, `/geo/provinces/`, `/geo/provincesr`, `/geo/wards/at`, `/hotels`, `/hotels/`, `/marketplace-activities`, `/marketplace-activities/`, `/marketplace-activities/packages/`, `/music-tracks`, `/trips/`, `/trips/search` (phân trang `skip` mặc định 0 + `limit` mặc định 10, tối đa 50, vượt → 422; `meta` có `total` + `skip`/`limit` — thêm ở Đợt 3, cùng mẫu `GET /search`), `/users/`, `/users/{id}`
- `/quest-builder`: `/questsr`, `/quests`
- `/quest-runs`: `/`
- `/quests`: ``, `/`
- `/referrals`: `/apply-coder`, `/status`, `/apply-code`
- `/reports`: ``
- `/reviews`: ``, `/`, `/activity-bookings/`, `/eligibility`, `/feedr`, `/places/`, `/users/me`, `/users/me/profile`
- `/routes`: `/day`
- `/saved-categories`: ``, `/`
- `/saved-places`: `/overview`, `/places/r`, `/recent`, `/remove`, `/saved-placesr`
- `/saved-posts`: ``, `/r`
- `/search`: ``
- `/settlements`: ``
- `/social-location`: `/jobs/`, `/jobs/me`, `/jobsr`
- `/trips`: ``, `/`, `/access-requests/pending`, `/following`, `/invitations/pending`, `/join-by-code`
- `/users`: `/`, `/blocksr`, `/discover`, `/me`, `/me/avatar`, `/me/birth-year`, `/me/settings`, `/searchr`, `/top-active`, `/{id}`
- `/wallet`: ``, `/converted`, `/reminders`
- `/weather`: ``
- `/ws`: `` (WebSocket)

---

## 7. Data Models (332 class có `fromJson` — phân theo nhóm)

> Tên field & kiểu dữ liệu chi tiết KHÔNG khôi phục được từ static AOT (chưa chắc — cần tra traffic thật hoặc tự thiết kế khớp UI & endpoint).

- **Người dùng**: `User`, `UserDto`, `UserProfile`, `UserInfo`, `DiscoverUser`, `TopActiveUser`, `UserBlock`, `UserReview`, `UserReviewProfile`
- **Trip**: `Trip`, `TripDto`, `TripDestination`, `TripDestinationDto`, `TripMember`, `TripInvitation`, `TripAccessRequest`, `TripStats`, `TripStatsDto`, `TripLedger`, `TripMemory`, `PublicTrip`, `PublicTripDestination`
- **Địa điểm**: `ContributedPlaceModel`, `ContributionModel`, `ContributorSummaryModel`, `ExistingPlaceSummary`, `SocialLocationPlaceCandidate`, `QuestPlaceHit`, `PlaceEdit`
- **Hoạt động**: `Activity`, `ActivityDto`, `ActivityBooking`, `ActivityExpense`, `ActivityItineraryItem`, `ActivityWhatToExpect`, `CreateActivityRequestDto`, `BookingChangeRequest`, `BookSlot`, `BookSlotDefinition`, `BookSkeletonDefinition`
- **Check-in**: `Checkin`, `CheckinPhoto`, `CheckinContext`, `CheckinTarget`, `CheckinLikeResult`, `CheckinLinkedReview`, `CheckinOfflineDraft`
- **Review**: `Review`, `UserReview`, `ReviewScore`, `ReviewPartnerResponse`
- **Chi phí / Ví**: `Expense`, `ExpenseParticipant`, `ExpensePayer`, `ExpenseSplit`, `Settlement`, `SettlementDto`, `BudgetOverview`, `BudgetOverviewDto`, `WalletData`, `WalletExpense`, `WalletExpenseSplit`, `WalletPerson`, `WalletDebt`, `WalletCategorySummary`, `WalletCurrencySummary`, `WalletConverted`, `ReceiptScanResult`, `ReceiptScanAccess`, `PublicExpense`
- **Chat / AI**: `ChatConversation`, `ChatMessage`, `ChatParticipant`, `ChatReaction`, `ChatReplyPreview`, `ChatInboxUpdate`, `ChatOutboxEntry`, `ChatAssistantInfo`, `AssistantThread`, `AssistantThreadPage`, `AssistantTurn`, `AssistantStep`, `AssistantProposal`
- **AI Trip**: `AiTripJob`, `AiTripEligibility`, `AiTripProgressEvent`, `AiCreditWallet`, `AiCreditTransaction`, `AiCreditTransactionPage`
- **Sao / PRO**: `StarWallet`, `StarTransaction`, `StarExchangeTerms`, `SubscriptionSummary`
- **Feed / Post**: `FeedForYouPage`, `FeedSearchPage`, `FeedSearchCounts`, `FeedHide`, `FollowingMoments`, `SavedPost`, `SavedPostPage`, `PublicNote`, `PublicMemoryImage`
- **Quest**: `QuestPack`, `QuestDraft`, `QuestRunState`, `QuestSummary`, `QuestPublicDetail`, `QuestPublicSummary`, `QuestLocalRun`, `QuestLocalAnswer`, `QuestLocalArTap`, `QuestLocalCheckpoint`, `QuestLocalClue`, `QuestLocalStopVisit`, `QuestArMarker`, `QuestArObject`, `QuestArClip`, `QuestArTapResult`, `QuestEntitlement`, `QuestHistoryEntry`, `QuestPendingStopVisit`, `QuestPlaceHit`, `QuestProximity`, `QuestSearchArea`, `QuestStop`, `QuestStopVisitResult`, `RunChoice`, `RunQuestion`
- **Tracker**: `TrackDay`, `TrackDaySummary`, `TrackSegment`, `TrackVisit`, `TrackRecap`, `TrackChunkUploadResult`, `TrackRecorderStartRequest`, `TrackSettings`, `TrackShareRoute`, `TrackProvince`, `TrackDeletionResult`, `TrackerConfig`, `TrackerNotificationStrings`
- **Passport / Geo / Weather**: `VisitedWard`, `CityWeather`, `CityWeatherDay`, `CityWeatherAlert`, `CityAirQuality`, `CityStoryFeed`, `CityStoryGroup`, `CityStoryItem`, `CityStoryLikeResult`, `CityStoryPlaceSummary`, `BBox`, `TimezoneInfo`
- **Khác**: `AppConfig`, `AppNotification`, `ConsentState`, `ReferralStatus`, `VerificationDocument`, `EventAttendee`, `EventTimeInterval`, `SavedItem`, `SavedCategory`, `SavedCategoryDetail`, `SavedItemsOverview`, `SavedPlaceCategory`, `RecentSavedPlace`, `TravelBook`, `TravelBookPage`, `Feature`, `AnswerResult`

---

## 8. Bảng ánh xạ Màn hình ↔ Tài nguyên Free (Catalog)

| Màn hình / Tính năng | Nguồn tái sử dụng miễn phí (Catalog) |
|---|---|
| Khung app, Splash, Onboarding, Auth | `Travenor` (MIT), `fluttertemplates.dev/templates/auth-flow/` (MIT), `Best-Flutter-UI-Templates` (MIT), `LottieFiles` + `unDraw` (MIT) |
| Home / Map, Explore, Friends Map | `flutter_map` (BSD-3-Clause) + OpenStreetMap (hoặc `mapbox_maps_flutter` nếu có token riêng), `Destination Cards`, `Map View`, `Place Detail` (`fluttertemplates.dev`, MIT) |
| Feed xã hội, Post, Comment | `Photo Feed`, `Stories Bar`, `Comments Thread`, `Post Composer` (`fluttertemplates.dev`, MIT), `flutter_rating_bar`, `cached_network_image` |
| Trip (6 tab), Lịch trình gọn, Budget | `WanderXP` (MIT), `Trip Itinerary` (`fluttertemplates.dev`, MIT), `timeline_tile`, `table_calendar`, `FinTracker` (MIT) |
| Check-in, Passport, Tracker | `Location Picker`, `Directions` (`fluttertemplates.dev`, MIT), `geolocator`, `image_picker`, `pro_image_editor` (kiểm tra license trước khi dùng) |
| Chat & Trợ lý AI Pengoo | `flutter_chat_ui` (Apache-2.0) + `Team Chat` (`fluttertemplates.dev`, MIT) |
| Marketplace, Booking, Ví | `Food Delivery App`, `Listings Grid`, `Listing Detail`, `Checkout Flow`, `Order History` (`fluttertemplates.dev`, MIT), `Shope` (MIT) |
| Travel book: xuất DOCX | Server render bằng `python-docx` (`POST /v1/api/book/export-docx`, SUY LUẬN — đặc tả không có endpoint này); client tải bytes + chia sẻ qua `share_plus`; Mock trả null |
| Ảnh cache đĩa | `cached_network_image` + `flutter_cache_manager` (`lib/shared/widgets/app_image_cache.dart`, Đợt 3 — C10): `AppImage`/`AppAvatar` tải qua cache đĩa, lỗi 404 vẫn hiện placeholder, ảnh asset local không chạm mạng |
| Nhìn lại chuyến đi (trip_lookback) | Client-only từ `GET /v1/api/trips` có sẵn (Đợt 3 — C9, không thêm endpoint): "đã qua" = endDate trước hôm nay, thiếu endDate suy ra `startDate + dayCount - 1`; route `/lookback` + `/lookback/:id` |
| Màn detail đa ngôn ngữ | `AppStrings` 111 key × 12 locale (Đợt 3 — C11); tiền tệ vẫn VND ở mọi locale (không quy đổi) |
| AI Trip | `trip-planner-genai` (MIT), `compass-ai-travel-planning-sample-flutter` (Apache-2.0, tham khảo) |
| Icon & Font | `flutter_lucide` (ISC) + `google_fonts` (`Be Vietnam Pro`, OFL) |

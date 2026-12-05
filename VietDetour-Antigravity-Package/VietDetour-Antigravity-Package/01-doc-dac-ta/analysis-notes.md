# OnDetour (app.ondetour) v1.0.27 — Ghi chú phân tích thô

Ngày phân tích: 2026-12-05. Nguồn: XAPK tải từ APKPure (80.521.178 byte), base APK 17.387.712 byte + split config.armeabi_v7a (62.514.235 byte, chứa libapp.so 27.771.468 byte).

## 1. Định danh

- App: OnDetour (tên gốc trong code: GoRoute — package Dart `goroute_fe`, Firebase project `goroute-1d089`)
- Package: app.ondetour — versionName 1.0.27, versionCode 26
- minSdk 24, targetSdk 36, compileSdk 36 (Android 16)
- Slogan: "Đồng hành cùng bạn khám phá thế giới"
- Mascot: Pengoo (chim cánh cụt 🐧) — widget home screen: "Hi, I'm Pengoo!"
- Deep link: https://onestudy.id.vn/goroute/u/ (app link autoVerify) + app_links plugin
- Legal host: https://hvan128.github.io/ondetour-legal/ (terms + privacy)
- Feedback: Google Forms (docs.google.com/forms/d/10-OaLvtXgd3CsscJNWBun7fG9R2tlPivRa2wETScwcM/edit)

## 2. Tech stack (xác định được)

- Flutter (Dart AOT, libapp.so 27,7 MB; libflutter.so 8,1 MB) + Riverpod (provider), go_router (StatefulShellRoute, 3 StatefulShellBranch), Dio (dio_client, interceptors: api/auth/error/response/retry, JWT + token_refresher, request_replay)
- State/cache offline-first: offline_json_cache, offline_json_files, trip_offline_store, offline_idempotency, legacy_prefs_cache_migration; flutter_secure_storage (JWT access/refresh token, Bearer); sqflite; shared_preferences
- Realtime: WebSocket /v1/api/ws + trip_realtime_client (trip_realtime_router, TripRealtimeEvent, UserRealtimeEvent)
- Map: Mapbox (mapbox_maps_flutter, libmapbox-maps.so 8,8 MB, libmapbox-common.so 4,3 MB; MAPBOX_ACCESS_TOKEN trong assets/flutter_assets/.env — GIÁ TRỊ KHÔNG GHI Ở ĐÂY, xem mục 9) + Goong proxy qua backend (/v1/api/goong/*) + Google Maps redirect cho chỉ đường
- Firebase: core, auth, analytics, crashlytics, messaging (FCM channel `goroute_default`); NHƯNG manifest tắt thu thập analytics + crashlytics (firebase_analytics_collection_enabled=false, firebase_crashlytics_collection_enabled=false)
- ML Kit: barcode (mobile_scanner + ML Kit barcode), on-device translate (libtranslate_jni.so 12 MB, google_mlkit_translation; fallback translate.googleapis.com)
- Media: camera (camerax), image_picker, photo_manager, video_player, just_audio + audio_session, record (librecord), flutter_tts, pro_image_editor (shader pixelate.frag), image_processing_util_jni
- Home widget Android: Glance (widget_postcard_small/medium, 2x2 ô, min 110dp) — "Your next trip, friends' check-ins and Pengoo's picks"
- Khác: app_links, receive_sharing_intent (nhận share text/link từ app khác), share_plus, url_launcher, wakelock_plus, workmanager, flutter_foreground_task (ghi track GPS nền), geolocator, sensors_plus, flutter_timezone, device_info_plus, package_info_plus, battery_plus, connectivity_plus, in_app_purchase (1 lần xuất hiện — SKU không hardcode, lấy từ server/Play Console)
- Shaders: ink_sparkle.frag (hiệu ứng lấp lánh mực), stretch_effect.frag (hiệu ứng kéo giãn overscroll); pro_image_editor pixelate.frag
- 41 plugin Flutter (xem danh sách đầy đủ trong báo cáo DOCX mục 10)

## 3. Cấu trúc code Dart (từ đường dẫn package:goroute_fe — 1549 file)

- lib/main.dart; core/: analytics, app, bootstrap, config (api_config, env_config, mapbox_config), constants, currency, errors, localization, logging, navigation, network (dio_client, api_envelope, api_interceptor, error_interceptor, response_interceptor, retry_interceptor, jwt_expiry, token_refresher, session_expiry, connectivity_monitor, request_replay, device_time_zone, accept_language, utc_datetime_response_interceptor), notifications, offline, realtime, router (app_router + routes/: chat, core, discovery, marketplace, meetup, offline, partner, profile, quest, trip, utility; post_detail_routes, route_content_frames, route_match_walk, router_access_resolver, router_redirect_policy, shell_tab_locations, safe_back_button_dispatcher), services, storage, theme (app_theme, app_tokens, app_fonts, app_system_ui, theme_provider, tokens/app_layout, tokens/app_shadows, extensions), utils
- features/ (45 module, 1207 file): trip_detail 126, home 92, partner 90, tracker 77, quest 70, marketplace 62, profile 60, budget 55, checkin 45, chat 43, feed 41, explore 37, food 27, events 27, saved_items 26, trip_lookback 24, collaboration 24, post 23, meetups 23, tour 22, notifications 16, auth 16, place_edit 14, activity_booking 14, review 12, onboarding 11, contribution 11, travel_book 10, social_location_share 10, offline_mode 10, notes 10, comments 10, map 8, itinerary_export 8, passport 6, home_widget 6, ai_credit 6, subscription 5, stars 5, moments 5, legal 5, geo 5, moderation 4, app_config 4, app_update 2
- shared/: widgets 181 file, utils 31, models 13, services 4, providers 4, data 3, application 2
- Kiến trúc mỗi feature: application/ (provider/controller) + data/ (datasources, dtos, repository) + presentation (theo mẫu trip_detail)

## 4. API — 192 endpoint (đường dẫn /v1/api/...)

Base URL: CHƯA xác định được từ static — chỉ thấy host onestudy.id.vn qua deep link `https://onestudy.id.vn/goroute` và pathPrefix `/goroute/u/`. Có thể API ở cùng host `https://onestudy.id.vn/v1/api/...` hoặc host khác; cần xác nhận bằng bắt traffic runtime. Tất cả endpoint dạng `/v1/api/...` (xem danh sách đầy đủ bên dưới — 192 dòng, đã lọc trùng từ strings libapp.so).

Nhóm endpoint:
- auth: /v1/api/auth/google, /v1/api/auth/logout, /v1/api/auth/refresh (JWT Bearer, flutter_secure_storage)
- users/me: /v1/api/users/me, /avatar, /birth-year, /settings, /search, /discover, /top-active, /v1/api/users/{id}, /blocks
- trips: /v1/api/trips, /{id}, /following, /invitations/pending, /access-requests/pending, /join-by-code; public: /v1/api/public/trips/, /search
- places: /v1/api/places, /{id}, /search, /search/sub-type-counts, /trending, /map-tiles; contributions: /v1/api/contributions (+/me, /me/places, /places/{id}, /check); place-edit-suggestions /me
- checkins: /v1/api/checkins (+/mine, /feed, /following, /context, /events/{id}, /locations/{id}, /places/{id}, /trips/{id}, /users/{id}, /videos, /visited-wards)
- feed/posts: /v1/api/posts (+/feed, /following), /v1/api/feed/for-your, /events, /feedback, /impressions; saved-posts; content-comments (+/count); following/moments (+/read)
- reviews: /v1/api/reviews (+/places/{id}, /activity-bookings/{id}, /eligibility, /feed, /users/me, /users/me/profile)
- expenses/budget: /v1/api/personal-expenses, /v1/api/expenses/receipt-scan (+/me), /v1/api/settlements; wallet: /v1/api/wallet (+/converted, /reminders); me/stars, /stars/exchange, /me/ai-credits (+/transactions)
- ai: /v1/api/ai-trips/eligibility, /v1/api/ai-trip-generations/active, /stream, /r...; /v1/api/assistant/conversation(s), /profile, /proposals, /mer...
- activity booking: /v1/api/activity-bookings (+/search, /search/by-place), /v1/api/activity-orders; marketplace: /v1/api/marketplace-cart (+/items), /marketplace-chat (+/conversations, /unread-count); public marketplace-activities (+/packages)
- hotels: /v1/api/hotel-bookings, /v1/api/public/hotels (+/{id}); partner: /v1/api/partner (+/activities, /activities/media, /activities/orders/redeem, /conversations, /conversations/templates, /hotels, /hotels/media, /organizations, /places, /reviews), /v1/api/partner-onboarding (+/drafts, /me)
- quests: /v1/api/quests (+/{id}), /v1/api/quest-runs/, /v1/api/quest-builder/quests, /v1/api/me/quest-runs
- events/meetups: /v1/api/events (+/mine), /v1/api/meetups (+/context, /mine...)
- checkin/passport: /v1/api/passport (+/timeline, /locations-map, /map, /users/{id}); /v1/api/me/tracks; /v1/api/routes/day
- notifications: /v1/api/notifications (+/devices, /read-all, /unread-count); devices: /v1/api/devices/
- geo/weather: /v1/api/public/geo (+/provinces, /provinces/{id}, /wards/at), /v1/api/goong/autocomplete, /geocode, /place-detail, /v1/api/weather, /v1/api/location-images
- files: /v1/api/files/upload, /upload-multiple, /upload-audio
- social-location: /v1/api/social-location/jobs (+/me); search: /v1/api/search; saved: /v1/api/saved-categories, /saved-places (+/overview, /recent, /remove, /places), /saved-posts
- public/config: /v1/api/public/configs, /v1/api/public/events, /v1/api/public/users/{id}, /v1/api/public/music-tracks, /v1/api/public/trips/search
- misc: /v1/api/book/pages/{id} (travel book), /v1/api/city-stories (+/feed), /v1/api/consents (+/me), /v1/api/me/privacy-zones, /me/subscription, /v1/api/referrals/apply-code, /status, /v1/api/reports, /v1/api/ws (WebSocket realtime)

### Danh sách đầy đủ 192 endpoint (đường dẫn, đã sort)

```
/v1/api/activity-bookings/
/v1/api/activity-bookings/search
/v1/api/activity-bookings/search/by-place
/v1/api/activity-orders
/v1/api/activity-orders/
/v1/api/ai-trip-generations/active
/v1/api/ai-trip-generations/r
/v1/api/ai-trip-generations/stream
/v1/api/ai-trips/eligibilityr
/v1/api/assistant/conversation
/v1/api/assistant/conversations
/v1/api/assistant/conversations/
/v1/api/assistant/mer
/v1/api/assistant/profile
/v1/api/assistant/proposals/r
/v1/api/auth/google
/v1/api/auth/logout
/v1/api/auth/refreshr
/v1/api/authr
/v1/api/book/pages/
/v1/api/checkins
/v1/api/checkins/
/v1/api/checkins/context
/v1/api/checkins/events/
/v1/api/checkins/feed
/v1/api/checkins/following
/v1/api/checkins/locations/
/v1/api/checkins/mine
/v1/api/checkins/places/
/v1/api/checkins/trips/
/v1/api/checkins/users/
/v1/api/checkins/videos
/v1/api/checkins/visited-wards
/v1/api/city-stories/
/v1/api/city-stories/feed
/v1/api/consents
/v1/api/consents/me
/v1/api/content-comments
/v1/api/content-comments/
/v1/api/content-comments/count
/v1/api/contributions
/v1/api/contributions/
/v1/api/contributions/check
/v1/api/contributions/me
/v1/api/contributions/me/places
/v1/api/contributions/places/
/v1/api/devices/
/v1/api/events
/v1/api/events/
/v1/api/events/mine
/v1/api/expenses/receipt-scan
/v1/api/expenses/receipt-scan/me
/v1/api/feed/events
/v1/api/feed/feedback
/v1/api/feed/feedback/
/v1/api/feed/for-your
/v1/api/feed/impressions
/v1/api/files/upload-audio
/v1/api/files/upload-multiple
/v1/api/files/uploadr
/v1/api/following/moments
/v1/api/following/moments/read
/v1/api/foods
/v1/api/goong/autocomplete
/v1/api/goong/geocode
/v1/api/goong/place-detail
/v1/api/hotel-bookings
/v1/api/hotel-bookings/
/v1/api/location-images
/v1/api/location-images/
/v1/api/marketplace-cart
/v1/api/marketplace-cart/items
/v1/api/marketplace-cart/items/
/v1/api/marketplace-chat
/v1/api/marketplace-chat/conversations
/v1/api/marketplace-chat/conversations/unread-count
/v1/api/me/ai-credits
/v1/api/me/ai-credits/transactions
/v1/api/me/privacy-zones
/v1/api/me/quest-runs
/v1/api/me/stars
/v1/api/me/stars/exchange
/v1/api/me/subscription
/v1/api/me/tracks
/v1/api/meetups
/v1/api/meetups/
/v1/api/meetups/context
/v1/api/meetups/miner
/v1/api/notifications
/v1/api/notifications/
/v1/api/notifications/devices
/v1/api/notifications/read-all
/v1/api/notifications/unread-count
/v1/api/partner
/v1/api/partner-onboarding
/v1/api/partner-onboarding/drafts
/v1/api/partner-onboarding/me
/v1/api/partner/activities
/v1/api/partner/activities/media
/v1/api/partner/activities/orders/redeem
/v1/api/partner/conversations
/v1/api/partner/conversations/templates
/v1/api/partner/hotels
/v1/api/partner/hotels/mediar
/v1/api/partner/organizations
/v1/api/partner/places
/v1/api/partner/reviews
/v1/api/passport
/v1/api/passport/locations-map
/v1/api/passport/mapr
/v1/api/passport/timeline
/v1/api/passport/users/
/v1/api/personal-expenses
/v1/api/personal-expenses/
/v1/api/place-edit-suggestions/
/v1/api/place-edit-suggestions/me
/v1/api/places
/v1/api/places/
/v1/api/places/map-tiles
/v1/api/places/search
/v1/api/places/search/sub-type-counts
/v1/api/places/trending
/v1/api/posts
/v1/api/posts/feed
/v1/api/posts/following
/v1/api/posts/policyr
/v1/api/public/configs
/v1/api/public/events
/v1/api/public/events/
/v1/api/public/geo
/v1/api/public/geo/provinces/
/v1/api/public/geo/provincesr
/v1/api/public/geo/wards/at
/v1/api/public/hotels
/v1/api/public/hotels/
/v1/api/public/marketplace-activities
/v1/api/public/marketplace-activities/
/v1/api/public/marketplace-activities/packages/
/v1/api/public/music-tracks
/v1/api/public/trips/
/v1/api/public/trips/search
/v1/api/public/users/
/v1/api/quest-builder/questsr
/v1/api/quest-runs/
/v1/api/quests
/v1/api/quests/
/v1/api/referrals/apply-coder
/v1/api/referrals/status
/v1/api/reports
/v1/api/reviews
/v1/api/reviews/
/v1/api/reviews/activity-bookings/
/v1/api/reviews/eligibility
/v1/api/reviews/feedr
/v1/api/reviews/places/
/v1/api/reviews/users/me
/v1/api/reviews/users/me/profile
/v1/api/routes/day
/v1/api/saved-categories
/v1/api/saved-categories/
/v1/api/saved-places/overview
/v1/api/saved-places/places/r
/v1/api/saved-places/recent
/v1/api/saved-places/remove
/v1/api/saved-placesr
/v1/api/saved-posts
/v1/api/saved-posts/r
/v1/api/search
/v1/api/settlements
/v1/api/social-location/jobs/
/v1/api/social-location/jobs/me
/v1/api/social-location/jobsr
/v1/api/trips
/v1/api/trips/
/v1/api/trips/access-requests/pending
/v1/api/trips/following
/v1/api/trips/invitations/pending
/v1/api/trips/join-by-code
/v1/api/users/
/v1/api/users/blocksr
/v1/api/users/discover
/v1/api/users/me
/v1/api/users/me/avatar
/v1/api/users/me/birth-year
/v1/api/users/me/settings
/v1/api/users/searchr
/v1/api/users/top-active
/v1/api/wallet
/v1/api/wallet/converted
/v1/api/wallet/reminders
/v1/api/weather
/v1/api/ws
```

(Lưu ý: một số chuỗi trong libapp.so bị cắt ở cuối do ký tự điều khiển, ví dụ `/v1/api/authr` thực chất là `/v1/api/auth/...`, `/v1/api/assistant/mer` là `/v1/api/assistant/...`. Đã giữ nguyên dạng trích được; khi build lại cần đối chiếu với traffic thật.)

## 5. Data model — 332 class có fromJson (tên class, field chưa khôi phục được)

Nhóm chính (tên đầy đủ trong DOCX mục 6): User/UserDto/UserProfile/UserInfo, Trip/TripDto/TripDestination/TripDestinationDto/TripMember/TripInvitation/TripAccessRequest/TripStats/TripStatsDto/TripLedger/TripMemory/PublicTrip/PublicTripDestination, Place (qua ContributedPlaceModel, ExistingPlaceSummary, SocialLocationPlaceCandidate, QuestPlaceHit, PlaceEdit...), Activity/ActivityDto/ActivityBooking/ActivityExpense/ActivityItineraryItem/ActivityWhatToExpect, Checkin/CheckinPhoto/CheckinContext/CheckinTarget/CheckinLikeResult/CheckinLinkedReview, Review/UserReview/ReviewScore/ReviewPartnerResponse, Expense/ExpenseParticipant/ExpensePayer/ExpenseSplit/Settlement/SettlementDto/BudgetOverview/BudgetOverviewDto, Wallet*: WalletData/WalletExpense/WalletExpenseSplit/WalletPerson/WalletDebt/WalletCategorySummary/WalletCurrencySummary/WalletConverted, Chat*: ChatConversation/ChatMessage/ChatParticipant/ChatReaction/ChatReplyPreview/ChatInboxUpdate/ChatOutboxEntry/ChatAssistantInfo, Feed*: FeedForYouPage/FeedSearchPage/FeedSearchCounts/FollowingMoments, Quest*: QuestPack(+Checkpoint/Choice/Clue/Question/Stop/Settings), QuestDraft(+...), QuestRunState, QuestSummary, QuestPublicDetail/Summary, QuestLocalRun, QuestArMarker/Object/Clip/TapResult, AiTrip*: AiTripJob/AiTripEligibility/AiTripProgressEvent, Assistant*: AssistantThread/Turn/Step/Proposal, AiCreditWallet/AiCreditTransaction, StarWallet/StarTransaction/StarExchangeTerms, SubscriptionSummary, TravelBook/TravelBookPage/BookSlot/BookSkeletonDefinition, Track*: TrackDay/TrackSegment/TrackVisit/TrackRecap/TrackChunkUploadResult, Passport: VisitedWard, CityWeather/CityWeatherDay/CityWeatherAlert/CityAirQuality, CityStory*, EventAttendee/EventTimeInterval, Marketplace: ActivityDto, Hotel (qua hotel-bookings), Partner: (partner onboarding drafts), Notification: AppNotification, ConsentState, ReferralStatus, VerificationDocument, DiscoverUser/TopActiveUser, PublicNote/PublicMemoryImage/PublicExpense, SavedItem/SavedCategory/SavedPlaceCategory/RecentSavedPlace, ExpenseReceipt: ReceiptScanResult/ReceiptScanAccess, Geo: BBox, TimezoneInfo, Feature, etc.

## 6. Màn hình & luồng (từ route groups + translations vi.json, 102 key gốc, 7713 key path)

- Splash (nền tối #0A0F1D) → Onboarding 4 slide (Tạo chuyến đi / Mời bạn bè / Khám phá / + slide ảnh friends_map, group_trip, share_spot, travel_map) → Legal consent (điều khoản + quyền riêng tư + analytics opt-in) → Auth (email/password, Google, Apple, Facebook button trong UI; đăng ký, quên mật khẩu) → Feature tour (create_trip_tour, trip_detail_tour, replay_home, replay_feed) → Shell chính
- Shell: go_router StatefulShellRoute, 3 StatefulShellBranch (thứ tự tab chính xác cần xác nhận runtime; các đích: Home/Bản đồ, Feed, Hồ sơ — suy ra từ feature + home keys)
- Home/Bản đồ: greeting theo giờ, trip sắp tới (upcoming/ongoing/past), tìm kiếm khu vực, địa điểm gần bạn, món ăn đặc sản, tour công khai, map/list toggle, FAB ghi hành trình (fab_record_trip), join by code
- Khám phá: tìm địa điểm (search + filter danh mục: nhà hàng, khách sạn, tham quan, mua sắm, văn hoá, thiên nhiên...), gợi ý theo thành phố, món ăn (food: nguyên liệu, cách ăn, biến thể theo vùng)
- Feed: For-you / Bạn bè / Gần đây / Trips / Drink; thời tiết (nhiệt độ, cảm giác như, độ ẩm, gió, mưa, mây, áp suất, chất lượng không khí); top active users; story/city-stories; like, comment, hide post/author, follow
- Trip detail: 6 tab — Tổng quan / Lịch trình / Ngân sách / Thành viên / Ảnh / Ghi chú; ngày (day tabs), thêm hoạt động (địa điểm, nhà hàng, khách sạn, phương tiện: đi bộ/xe máy/ô tô/xe bus/tàu/máy bay/phà), bản đồ lịch trình, gợi ý địa điểm gần, thời tiết từng ngày, tour guide (create_trip_tour/trip_detail_tour)
- Tạo trip: chọn phương thức (AI / thủ công / tham gia bằng mã), chọn điểm đến, chọn ngày, AI tạo lịch trình (stream, ai-credits), tối ưu bằng AI
- Check-in: chọn địa điểm → chụp ảnh (camera bắt buộc cho sao cao nhất; ảnh gallery thưởng thấp hơn) → caption → rating (tổng thể, món ăn, giá, không gian, dịch vụ) → xác thực vị trí (bán kính, verified ward/xã) → public/private → gắn vào trip/activity → sao thưởng (tối đa 50 sao/ngày)
- Passport: địa điểm đã đến, tỉnh đã đến, stamps, timeline, bản đồ locations-map
- Tracker: ghi hành trình GPS nền (foreground service), track theo ngày, địa điểm đã ghé, recap
- Quest: trình dựng quest (checkpoint, câu hỏi, gợi ý, lựa chọn, độ khó), chơi quest (hot/cold, AR: QuestArMarker/Object/Clip, quét QR/barcode qua mobile_scanner)
- Marketplace: đặt khách sạn, hoạt động/tour (đặt qua Klook link?), giỏ hàng, chat với đối tác, đơn hàng, redeem
- Partner: onboarding (draft listing), quản lý tổ chức/địa điểm/khách sạn/hoạt động, đơn đặt, inbox, đánh giá, lịch
- Chat/Assistant: inbox, hội thoại AI (assistant hỏi về chuyến đi, quán ăn, thời tiết), đề xuất (proposals)
- Profile: hồ sơ (tên, username, bio, avatar, mạng xã hội), thống kê (trips, reviews, check-ins, followers, following, likes, contributions, quests), rank (Beginner → Traveller → Explorer → Local Guide → Super Traveller...), sao (stars balance), referral code, đổi sao, cài đặt (ngôn ngữ, tiền tệ, theme sáng/tối/hệ thống, thông báo, quyền riêng tư), xóa tài khoản (gõ cụm xác nhận)
- Wallet/Ngân sách: chi phí, chia tiền (split đều/tùy chỉnh), người trả, quyết toán (settlement, ledger simplify), quét hóa đơn (receipt-scan), nhắc nợ
- Travel book: sách ảnh du lịch (tạo layout, slot, trang, thống kê ngày/địa điểm/thành phố/chi tiêu), xuất PDF (dart_pdf)
- Khác: saved items (collections), notes + todo list, memories (ảnh/video, pro mới được video), events/meetups, moments, food, contribution (đóng góp địa điểm mới qua Google Maps URL), place edit suggestions, report/moderation, app update (bắt buộc/tùy chọn), offline mode (banner, cached, queue đồng bộ)

## 7. UI spec (suy ra từ asset + strings)

- Màu chủ đạo: xanh dương sáng #10A3FE / #0FA2FD (từ app icon), nền splash tối #0A0F1D / #0A0E21; onboarding dùng nền xanh rất nhạt #EFF9FF + xanh #51BDFD/#44B8FE; nền sáng gần trắng #FEFEFE; có cả lightTheme + darkTheme (theme_provider, lựa chọn sáng/tối/hệ thống trong profile)
- Font: MaterialIcons + CupertinoIcons + lucide (flutter_lucide) + ProImageEditorIcons; google_fonts có trong strings (16 lần) + fonts.gstatic.com — font chữ nội dung có thể tải runtime qua google_fonts (tên font cụ thể không xác định được từ static)
- Component đặc trưng: bản đồ Mapbox (style, satellite/terrain/traffic toggle, pin, polyline lộ trình), bottom sheet, card địa điểm/trip, day tabs, carousel ảnh, shader ink_sparkle (hiệu ứng lấp lánh), stretch overscroll, FAB ghi hành trình, QR code mời, widget home Glance (Pengoo)
- Ngôn ngữ: 12 locale (en, vi, th, ja, zh-TW, zh-CN, ru, hi, ko, fr, de, es); tiền tệ: VND, USD, EUR, GBP, JPY, KRW, THB, SGD, AUD, CAD, TWD, RUB, INR
- Text UI chính: file assets/translations/{vi,en,...}.json (102 key gốc, 7713 key path, vi.json 418.294 byte)

## 8. Assets inventory (flutter_assets 7,5 MB)

- assets/app_icon.png 78.207 B; assets/background.jpg 214.889 B; assets/ggmap.png 99.026 B; assets/google.png; assets/apple.png 26.135 B; assets/icons/{facebook,google_maps,instagram}.svg; assets/images/feed_backdrop/{cloud_large,cloud_small}.webp; assets/images/instagram.webp 99.244 B; assets/images/tiktok.webp 66.474 B; assets/images/pengoo_avatar.png 174.334 B; assets/images/splash_phone.webp 23.852 B; splash_tablet.webp 23.654 B; onboarding_*.webp ~112–124 KB mỗi ảnh (friends_map, group_trip, share_spot, travel_map)
- assets/legal/: privacy_policy_*.md + terms_of_service_*.md × 12 ngôn ngữ (24 file, ~20–56 KB mỗi file)
- assets/translations/: 12 file JSON (~355–590 KB mỗi file; hi 590.068 B lớn nhất)
- shaders/: ink_sparkle.frag 21.856 B, stretch_effect.frag 17.624 B
- packages/: CupertinoIcons.ttf, lucide.ttf 152.876 B, ProImageEditorIcons.ttf, pixelate.frag, record_web js (fixwebmduration, worklet), flutter_local_notifications_web service worker, wakelock_plus no_sleep.js
- fonts/: MaterialIcons-Regular.otf 3.028 B
- .env (112 byte): chỉ chứa tên biến MAPBOX_ACCESS_TOKEN (giá trị token KHÔNG được ghi vào bất kỳ file nào)
- Native lib (armeabi-v7a): libapp.so 27,7 MB; libtranslate_jni.so 12 MB; libmapbox-maps.so 8,8 MB; libflutter.so 8,1 MB; libmapbox-common.so 4,3 MB; libc++_shared.so 856 KB; libimage_processing_util_jni.so 24 KB; libdatastore_shared_counter.so 8 KB; libsurface_util_jni.so 4 KB
- classes.dex 9.539.128 B; classes2.dex 205.280 B; classes3.dex 3.228.012 B (jadx: 8517 class, xong với 98 lỗi nhỏ)

## 9. Keys / secrets — CHỈ GHI LOẠI + VỊ TRÍ, KHÔNG GHI GIÁ TRỊ

- MAPBOX_ACCESS_TOKEN: có trong assets/flutter_assets/.env (1 biến duy nhất) — GIÁ TRỊ KHÔNG GHI, người build lại phải dùng token Mapbox của mình
- google_api_key + google_crash_reporting_api_key: có trong apktool res/values/strings.xml — GIÁ TRỊ ĐÃ BỊ CHE TRONG OUTPUT, KHÔNG GHI
- Firebase config (public client config, không phải secret): project goroute-1d089, google_app_id 1:604044402452:android:c0234b104669050a9aac01, storage goroute-1d089.firebasestorage.app, sender 604044402452, default_web_client_id 604044402452-f931v54drg4og1p5kju2s6pl5sjmb1q3.apps.googleusercontent.com
- Auth: JWT access/refresh token lưu flutter_secure_storage, header Bearer; Google Sign-In (web client id trên); Apple Sign-In; Facebook button có trong UI nhưng KHÔNG thấy plugin facebook_auth trong GeneratedPluginRegistrant (41 plugin) — có thể login Facebook qua OAuth web/server, cần xác nhận

## 10. Manifest (apktool)

- 25 quyền: INTERNET, POST_NOTIFICATIONS, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION, RECORD_AUDIO, CAMERA, READ_MEDIA_IMAGES, READ_MEDIA_VIDEO, READ_MEDIA_VISUAL_USER_SELECTED, WRITE_EXTERNAL_STORAGE (maxSdk 28), FOREGROUND_SERVICE (+SHORT_SERVICE), WAKE_LOCK, RECEIVE_BOOT_COMPLETED, ACCESS_NETWORK_STATE, READ_EXTERNAL_STORAGE (maxSdk 32), VIBRATE, c2dm RECEIVE, BIND_GET_INSTALL_REFERRER_SERVICE, ACCESS_WIFI_STATE, ACCESS_ADSERVICES_ATTRIBUTION, ACCESS_ADSERVICES_AD_ID, READ_GSERVICES, DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION, CHECK_LICENSE
- 11 activity: app.ondetour.MainActivity (singleTask, launcher, deep link https/onestudy.id.vn/goroute/u/, SEND text/*, home_widget LAUNCH), urllauncher WebViewActivity, Firebase auth GenericIdpActivity + RecaptchaActivity, credentials HiddenActivity, Google SignInHubActivity, GoogleApiActivity, Glance ActionTrampolineActivity + InvisibleActionTrampolineActivity, PlayCoreDialogWrapperActivity, LicenseActivity (com.pairip.licensecheck)
- 19 service: ML Kit discovery, Firebase ComponentDiscovery, FCM background + FCM service, ModuleDependencies, SystemForegroundService, CredentialProviderMetadataHolder, RevocationBoundService, FirebaseMessagingService, AppMeasurement (+Job), SessionLifecycleService, camera MetadataHolderService, GlanceRemoteViewsService, SystemJobService, RemoteViewsCompatService, Room MultiInstanceInvalidationService, TransportBackendDiscovery, JobInfoSchedulerService
- 17 receiver: VietdetourWidgetProvider, local notifications ×3 (Action/Scheduled/Boot), FCM receiver, SharePlusPendingIntent, FirebaseInstanceIdReceiver, AppMeasurementReceiver, Mapbox LocationUpdatesReceiver, Glance ×3, WorkManager ForceStop/Reschedule/Diagnostics, ProfileInstallReceiver, AlarmManagerScheduler
- 6 provider: MlKitInitProvider, FCM InitProvider, ImagePickerFileProvider, ShareFileProvider, Startup InitializationProvider, FirebaseInitProvider
- uses-feature: camera (required=false), glEs 0x30000 (required=true), wifi (required=false); queries: PROCESS_TEXT text/plain

## 11. Kinh tế trong app (stars / PRO / AI credits)

- Sao (stars): mở trip mới = 10 sao; check-in ảnh chụp trong app + vị trí xác thực = nhiều sao nhất, tối đa 50 sao/ngày; kiếm sao qua: check-in, mở huy hiệu Passport (thưởng 1 lần), có người clone public trip, mời traveler vào trip, nhập mã giới thiệu, review đạt 5 lượt hữu ích, đóng góp địa điểm được duyệt, chia sẻ công khai chuyến đã đi (≥5 ảnh kỷ niệm: cứ 5 hoạt động = 1 sao, tối đa 3); đổi sao (stars/exchange, có giới hạn)
- Quota tạo trip miễn phí là lifetime (trip đã xóa/archive/hoàn thành vẫn tính)
- PRO: subscription (pro_until, pro_no_expiry, pro_days_left); quyền PRO: video trong memory, chọn địa điểm check-in (place_selection_pro_only)
- AI credits: /v1/api/me/ai-credits (+transactions); AI trip generation stream; clone public trip tốn credits (clone_costs_credits, clone_needs_credits)

## 12. Giới hạn phân tích

- Code Dart gốc KHÔNG khôi phục được: libapp.so là AOT đã biên dịch, tên class đã obfuscate một phần; chỉ trích được tên file Dart (đường dẫn package), tên model (fromJson), chuỗi, endpoint
- Base URL API chưa xác định từ static (cần bắt traffic runtime hoặc xem backend)
- Thứ tự tab bottom navigation + một số route path chính xác chưa xác định (chỉ có tên route group)
- Màu chính xác từng màn hình + font chữ nội dung: chỉ suy ra từ icon/asset (xanh #10A3FE, nền tối #0A0F1D); cần chụp màn hình khi chạy app để lấy palette đầy đủ
- Logic server (tính sao, xếp hạng, gợi ý AI, giá marketplace) nằm ở backend, không có trong APK
- Không chạy được APK (không có máy/emulator) nên chưa quan sát runtime, chưa xem cây widget qua reFlutter/DevTools

/// Đường dẫn endpoint chuẩn `/v1/api/...` theo đặc tả OnDetour.
/// Backend trong repo hiện là backend-full nên authLogin là
/// `/v1/api/auth/login` (bản MVP cũ dùng `/v1/api/auth`).
class ApiConfig {
  const ApiConfig._();

  // Auth & Consents
  static const String authLogin = '/v1/api/auth/login';
  static const String authRegister = '/v1/api/auth/register';
  static const String authGoogle = '/v1/api/auth/google';
  static const String authLogout = '/v1/api/auth/logout';
  static const String authRefresh = '/v1/api/auth/refresh';
  static const String consents = '/v1/api/consents';
  static const String consentsMe = '/v1/api/consents/me';

  // Users & Public
  static const String users = '/v1/api/users';
  static const String usersMe = '/v1/api/users/me';
  static const String usersMeSettings = '/v1/api/users/me/settings';
  static const String usersTopActive = '/v1/api/users/top-active';
  static const String publicConfigs = '/v1/api/public/configs';
  static const String publicMarketplaceActivities =
      '/v1/api/public/marketplace-activities';

  // Places, Explore, Food, Weather
  static const String places = '/v1/api/places';
  static const String placesSearch = '/v1/api/places/search';
  static const String placesTrending = '/v1/api/places/trending';
  static const String foods = '/v1/api/foods';
  static const String weather = '/v1/api/weather';
  static const String savedPlaces = '/v1/api/saved-places';
  static const String savedPlacesOverview = '/v1/api/saved-places/overview';
  static const String savedPlacesRecent = '/v1/api/saved-places/recent';
  static const String savedPlacesRemove = '/v1/api/saved-places/remove';

  // Feed, Posts, Stories, Comments
  static const String cityStoriesFeed = '/v1/api/city-stories/feed';
  static const String feedForYou = '/v1/api/feed/for-your';
  static const String feedEvents = '/v1/api/feed/events';
  static const String feedFeedback = '/v1/api/feed/feedback';
  static const String feedImpressions = '/v1/api/feed/impressions';
  static const String posts = '/v1/api/posts';
  static const String postsFeed = '/v1/api/posts/feed';
  static const String postsFollowing = '/v1/api/posts/following';
  static const String contentComments = '/v1/api/content-comments';

  // Notifications, invitations & access requests (P0-3)
  static const String notifications = '/v1/api/notifications';
  static const String notificationsUnreadCount =
      '/v1/api/notifications/unread-count';
  static const String notificationsReadAll = '/v1/api/notifications/read-all';
  static const String notificationsDevices = '/v1/api/notifications/devices';
  static const String tripsInvitationsPending =
      '/v1/api/trips/invitations/pending';
  static const String tripsAccessRequestsPending =
      '/v1/api/trips/access-requests/pending';

  // Reviews & files (P0-6)
  static const String reviews = '/v1/api/reviews';
  static const String reviewsEligibility = '/v1/api/reviews/eligibility';
  static const String reviewsFeed = '/v1/api/reviews/feed';
  static const String filesUpload = '/v1/api/files/upload';
  static const String filesUploadMultiple = '/v1/api/files/upload-multiple';

  // Travel book (P1-1)
  static const String travelBook = '/v1/api/book';
  static const String travelBookPages = '/v1/api/book/pages';

  // Quest builder (P1-3)
  static const String questBuilder = '/v1/api/quest-builder/quests';

  // Referrals & profile (P1-5)
  static const String referralsStatus = '/v1/api/referrals/status';
  static const String referralsApply = '/v1/api/referrals/apply-code';
  static const String usersMeAvatar = '/v1/api/users/me/avatar';
  static const String usersSearch = '/v1/api/users/search';

  // P1-B1: Đóng góp địa điểm + đề xuất sửa địa điểm
  static const String contributions = '/v1/api/contributions';
  static const String contributionsCheck = '/v1/api/contributions/check';
  static const String contributionsMe = '/v1/api/contributions/me';
  static const String contributionsMePlaces = '/v1/api/contributions/me/places';
  static const String placeEditSuggestions =
      '/v1/api/place-edit-suggestions';
  static const String placeEditSuggestionsMe =
      '/v1/api/place-edit-suggestions/me';

  // P1-B1: Quyết toán + ví
  static const String walletConverted = '/v1/api/wallet/converted';
  static const String walletReminders = '/v1/api/wallet/reminders';

  // P1-B1: Chia sẻ vị trí xã hội + vùng riêng tư
  static const String socialLocationJobs = '/v1/api/social-location/jobs/';
  static const String socialLocationJobsMe = '/v1/api/social-location/jobs/me';
  static const String mePrivacyZones = '/v1/api/me/privacy-zones';

  // P1-B1: Moments bạn bè
  static const String followingMoments = '/v1/api/following/moments';
  static const String followingMomentsRead = '/v1/api/following/moments/read';
  static const String following = '/v1/api/following';

  // P1-B2: Trung tâm sao + ví AI credits
  static const String meStarsExchange = '/v1/api/me/stars/exchange';
  static const String meAiCreditsTransactions =
      '/v1/api/me/ai-credits/transactions';

  // P1-B2: Events + Meetups
  static const String events = '/v1/api/events';
  static const String eventsMine = '/v1/api/events/mine';
  static const String meetups = '/v1/api/meetups';
  static const String meetupsMine = '/v1/api/meetups/mine';
  static const String meetupsContext = '/v1/api/meetups/context';

  // P1-B2: Tìm kiếm tổng + tìm người dùng + chặn
  static const String search = '/v1/api/search';
  static const String usersDiscover = '/v1/api/users/discover';
  static const String usersBlocks = '/v1/api/users/blocks';

  // P1-B2: Bộ sưu tập đã lưu
  static const String savedCategories = '/v1/api/saved-categories';
  static const String savedPosts = '/v1/api/saved-posts';

  // P2-A: Đối tác (partner) + đăng ký đối tác
  static const String partner = '/v1/api/partner';
  static const String partnerActivities = '/v1/api/partner/activities';
  static const String partnerActivitiesMedia =
      '/v1/api/partner/activities/media';
  static const String partnerActivitiesRedeem =
      '/v1/api/partner/activities/orders/redeem';
  static const String partnerConversations = '/v1/api/partner/conversations';
  static const String partnerConversationTemplates =
      '/v1/api/partner/conversations/templates';
  static const String partnerHotels = '/v1/api/partner/hotels';
  static const String partnerHotelsMedia = '/v1/api/partner/hotels/media';
  static const String partnerOrganizations = '/v1/api/partner/organizations';
  static const String partnerPlaces = '/v1/api/partner/places';
  static const String partnerReviews = '/v1/api/partner/reviews';
  static const String partnerOnboarding = '/v1/api/partner-onboarding';
  static const String partnerOnboardingMe = '/v1/api/partner-onboarding/me';
  static const String partnerOnboardingDrafts =
      '/v1/api/partner-onboarding/drafts';

  // P2-A: Gói PRO + báo cáo vi phạm
  static const String meSubscription = '/v1/api/me/subscription';
  static const String reports = '/v1/api/reports';

  // P2-B: Goong proxy (MOCK trên backend — chưa có key Goong, không gọi
  // api goong thật) + hồ sơ công khai cho deep link /goroute/u/{id}
  static const String goongAutocomplete = '/v1/api/goong/autocomplete';
  static const String goongGeocode = '/v1/api/goong/geocode';
  static const String goongPlaceDetail = '/v1/api/goong/place-detail';
  static const String publicUsers = '/v1/api/public/users';

  // Trips, Budget, Check-in, Tracker, Quest
  static const String trips = '/v1/api/trips';
  static const String tripsJoinByCode = '/v1/api/trips/join-by-code';
  static const String tripsFollowing = '/v1/api/trips/following';
  static const String checkins = '/v1/api/checkins';
  static const String checkinsMine = '/v1/api/checkins/mine';
  static const String personalExpenses = '/v1/api/personal-expenses';
  static const String personalExpensesBudget =
      '/v1/api/personal-expenses/budget';
  static const String expensesReceiptScan = '/v1/api/expenses/receipt-scan';
  static const String settlements = '/v1/api/settlements';
  static const String meTracks = '/v1/api/me/tracks';
  static const String quests = '/v1/api/quests';
  static const String questRuns = '/v1/api/quest-runs/';

  // Phase 4: Marketplace, Wallet, Stars, AI Credits, AI Trip, Chat & Assistant
  static const String activityBookings = '/v1/api/activity-bookings/';
  static const String activityOrders = '/v1/api/activity-orders';
  static const String hotelBookings = '/v1/api/hotel-bookings';
  static const String marketplaceCart = '/v1/api/marketplace-cart';
  static const String marketplaceCartItems = '/v1/api/marketplace-cart/items';
  static const String wallet = '/v1/api/wallet';
  static const String meStars = '/v1/api/me/stars';
  static const String meAiCredits = '/v1/api/me/ai-credits';
  static const String aiTripEligibility = '/v1/api/ai-trips/eligibility';
  static const String aiTripGenerations = '/v1/api/ai-trip-generations';
  static const String aiTripStream = '/v1/api/ai-trip-generations/stream';
  static const String assistantConversations = '/v1/api/assistant/conversations';
  static const String assistantConversation = '/v1/api/assistant/conversation';
  static const String marketplaceChat = '/v1/api/marketplace-chat/conversations';
  static const String marketplaceChatUnreadCount =
      '/v1/api/marketplace-chat/conversations/unread-count';
  static const String publicHotels = '/v1/api/public/hotels';
  static const String publicEvents = '/v1/api/public/events';
  static const String publicTripsSearch = '/v1/api/public/trips/search';

  // §7.1: devices (đăng ký push), location-images, passport, routes/day,
  // WebSocket realtime. Ghi chú: các hằng này MỚI ở vòng §7.1 — trước đây
  // chưa từng được định nghĩa trong ApiConfig (không trùng với 13 hằng
  // chưa dùng mà audit cũ liệt kê).
  static const String devices = '/v1/api/devices';
  static const String locationImages = '/v1/api/location-images';
  static const String passport = '/v1/api/passport';
  static const String passportTimeline = '/v1/api/passport/timeline';
  static const String passportMap = '/v1/api/passport/map';
  static const String passportLocationsMap = '/v1/api/passport/locations-map';
  static const String routesDay = '/v1/api/routes/day';
  static const String ws = '/v1/api/ws';
}

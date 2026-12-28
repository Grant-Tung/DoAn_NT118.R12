import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/feed/application/feed_provider.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/map/data/cached_tile_provider.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:travelplanner/main.dart';
import 'package:travelplanner/shared/widgets/app_image.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';
import 'package:travelplanner/shared/widgets/grunt_mascot.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hiệu năng:
///
/// - ảnh lazy + decode đúng cỡ hiển thị (memCache).
/// - feed không tải lại khi chuyển tab rồi quay lại.
/// - tile bản đồ cache đĩa + retry + banner/thử lại.
/// - app vào màn chính mà không chờ khởi tạo nặng.
///
/// Cơ chế chờ trong widget test (xem
/// `test/image_disk_cache_test.dart`): body `testWidgets` chạy trong
/// fake-async zone — các bước async chứa IO thật (đọc/ghi file đĩa của
/// `flutter_cache_manager`) KHÔNG tiến triển khi chỉ `pump()`; chúng chỉ
/// chạy trong `tester.runAsync()`. Vì vậy mỗi lần chờ đều xen kẽ
/// `runAsync(Future.delayed 200ms)` + `pump()`. `CacheStore` còn đặt
/// một Timer dọn dẹp 10 giây (fake timer) sau mỗi lần đọc cache nên cuối
/// mỗi test dùng cache manager phải `pump(Duration(seconds: 11))` để
/// timer đó cháy hết, nếu không framework báo "A Timer is still pending".

/// PNG 1x1 trong suốt, hợp lệ để Flutter decode trong test.
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// HTTP client giả (mức `package:http`): đếm mọi request, trả PNG thật
/// cho URL thường; `failFirst` request đầu trả 500, `failAll` thì mọi
/// request đều 500. Không chạm mạng thật.
class _CountingHttpClient extends http.BaseClient {
  _CountingHttpClient({
    required this.pngBytes,
    this.failFirst = 0,
    this.failAll = false,
  });

  final Uint8List pngBytes;
  final int failFirst;
  bool failAll;
  int requestCount = 0;
  final List<String> requestedUrls = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    requestedUrls.add(request.url.toString());
    if (failAll || requestCount <= failFirst) {
      return http.StreamedResponse(
        const Stream.empty(),
        500,
        request: request,
      );
    }
    return http.StreamedResponse(
      Stream.value(pngBytes),
      200,
      request: request,
      contentLength: pngBytes.length,
      headers: {'content-type': 'image/png'},
    );
  }
}

/// `path_provider` thật cần plugin nền tảng (không có trong `flutter
/// test`) nên fake cả `getTemporaryDirectory()` (file cache) lẫn
/// `getApplicationSupportDirectory()` (file JSON metadata của
/// `JsonCacheInfoRepository`) về thư mục tạm riêng của từng test.
class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.tempPath);

  final String tempPath;

  @override
  Future<String?> getTemporaryPath() async => tempPath;

  @override
  Future<String?> getApplicationSupportPath() async => tempPath;
}

/// HttpClient giả mức `dart:io`: mọi request đều trả PNG 1x1 (200).
/// Dùng qua [HttpOverrides.global] để [AppImageCache.instance] mặc định
/// (không có điểm chích cacheManager — vd: ảnh trong [FeedScreen]) cũng
/// không gọi mạng thật trong test.
class _MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _MockHttpClient();
}

class _MockHttpClient extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _MockHttpClientRequest();

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _MockHttpClientRequest();

  @override
  void close({bool force = false}) {}
}

class _MockHttpClientRequest extends Fake implements HttpClientRequest {
  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  Future<HttpClientResponse> close() async =>
      _MockHttpClientResponse(_tinyPng);

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }
}

class _MockHttpHeaders extends Fake implements HttpHeaders {
  final _values = <String, List<String>>{};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = [value.toString()];
  }

  @override
  List<String>? operator [](String name) => _values[name.toLowerCase()];

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach(action);
  }
}

class _MockHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _MockHttpClientResponse(this._bytes);

  final Uint8List _bytes;

  @override
  int get statusCode => 200;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpHeaders get headers {
    final h = _MockHttpHeaders();
    h.set('content-type', 'image/png');
    h.set('content-length', _bytes.length.toString());
    return h;
  }

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(
    invocation,
  );
}

/// Xen kẽ cửa sổ async thật (`runAsync`) và `pump()` cho tới khi
/// [condition] đúng hoặc hết lượt. Trả về true nếu điều kiện đạt.
Future<bool> _waitFor(
  WidgetTester tester,
  Future<bool> Function() condition, {
  int rounds = 25,
}) async {
  for (var i = 0; i < rounds; i++) {
    if (await condition()) return true;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    // Pump CÓ duration để đồng hồ fake cũng tiến (timer retry của tile
    // / delay skeleton chạy trên fake timer, không chỉ IO thật).
    await tester.pump(const Duration(milliseconds: 300));
  }
  return condition();
}

/// Cho timer dọn dẹp 10 giây của `CacheStore` cháy hết trước khi test
/// kết thúc (tránh lỗi post-test "A Timer is still pending").
Future<void> _drainCleanupTimer(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 11));
}

/// Chạy [body] trong một zone con có guard riêng, thu lại các lỗi async
/// không ai xử lý rồi trả về danh sách đó để test assert.
///
/// Cần cho các test tile LỖI (fail-all, MapScreen banner): lỗi tải tile
/// đã được xử lý đúng qua `ImageStreamListener.onError` (banner hiện,
/// retry đếm đủ) NHƯNG cùng một `HttpException` đó vẫn thoát ra zone
/// dưới dạng uncaught async error — do pipeline ảnh của Flutter +
/// `BehaviorSubject` của flutter_cache_manager phát lỗi 2 lần (1 lần cho
/// listener, 1 lần cho zone) — và framework sẽ fail test vì lỗi đó dù
/// test đã assert đúng hành vi. Guard này chỉ thu lỗi, không nuốt lỗi
/// của chính body (`expect` fail vẫn ném ra ngoài bình thường); test
/// phải assert mọi lỗi thu được đều là loại mong đợi (vd: HttpException).
Future<List<Object>> _collectUncaughtErrors(
  Future<void> Function() body,
) async {
  final errors = <Object>[];
  Object? bodyError;
  StackTrace? bodyStack;
  await runZonedGuarded(
    () async {
      try {
        await body();
      } catch (e, s) {
        // Lỗi của chính body (expect fail) phải ném ra ngoài ngay;
        // nếu để zone guard nuốt, future không bao giờ hoàn thành
        // và test treo tới timeout 10 phút.
        bodyError = e;
        bodyStack = s;
      }
    },
    (Object e, StackTrace s) => errors.add(e),
  );
  if (bodyError != null) {
    Error.throwWithStackTrace(bodyError!, bodyStack ?? StackTrace.current);
  }
  return errors;
}

/// Cho các timer stagger (vd: FadeSlideIn delay tối đa 240ms) cháy hết
/// trước khi test kết thúc.
Future<void> _drainStaggerTimers(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
}

/// Đợi một future IO thật (vd: đọc cache đĩa) hoàn thành, bằng cách xen kẽ
/// `runAsync` + `pump()` như mọi chỗ chờ khác trong file.
///
/// KHÔNG dùng `await tester.runAsync(() => future)` trực tiếp: future IO
/// của flutter_cache_manager được tạo trong fake-async zone, các bước
/// hoàn thành của nó chỉ chạy khi `pump()` flush microtask của fake zone;
/// `runAsync` một mình không flush nên có thể treo mãi — đã gặp thật:
/// test cache đĩa treo ở `getFileFromCache` khi chạy sau test retry (lúc
/// thì pass, lúc thì treo tới hết timeout, tùy số vòng pump trước đó đã
/// flush được bao nhiêu microtask nền). Hết lượt mà chưa xong thì ném
/// [StateError] để test fail nhanh với lý do rõ ràng thay vì treo.
Future<T> _awaitRealIo<T>(
  WidgetTester tester,
  Future<T> Function() start, {
  int rounds = 30,
}) async {
  T? result;
  Object? error;
  var done = false;
  start().then(
    (v) {
      result = v;
      done = true;
    },
    onError: (Object e, StackTrace s) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < rounds && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
  if (!done) {
    throw StateError(
      'IO thật chưa xong sau $rounds vòng runAsync/pump — '
      'có thể future còn chờ microtask của fake zone chưa được flush',
    );
  }
  if (error != null) throw error!;
  return result as T;
}

/// Repo feed đếm số lần gọi API + cho phép test chích danh sách bài
/// (ảnh URL https) thay cho mock mặc định (ảnh asset).
class _CountingFeedRepository implements FeedRepository {
  _CountingFeedRepository(this._inner);

  final MockFeedRepository _inner;

  int getForYouCalls = 0;
  int getTopActiveCalls = 0;
  int getFeedEventsCalls = 0;

  /// null = dùng mock mặc định; non-null = trả danh sách này.
  List<FeedPost>? postsOverride;

  @override
  Future<List<FeedPost>> getForYouPosts() async {
    getForYouCalls++;
    if (postsOverride != null) return postsOverride!;
    return _inner.getForYouPosts();
  }

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async {
    getTopActiveCalls++;
    return _inner.getTopActiveUsers();
  }

  @override
  Future<List<FeedEvent>> getFeedEvents() async {
    getFeedEventsCalls++;
    return const [];
  }

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) => _inner.createPost(
    authorName: authorName,
    placeName: placeName,
    address: address,
    category: category,
    caption: caption,
  );

  @override
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  ) => _inner.toggleLike(postId, currentLiked, currentCount);

  @override
  Future<bool> toggleSave(String postId, bool currentSaved) =>
      _inner.toggleSave(postId, currentSaved);

  @override
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  ) => _inner.addComment(postId, authorName, content);

  @override
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
    String? placeId,
    bool locationVerified = false,
  }) => _inner.createCheckin(
    placeName: placeName,
    caption: caption,
    rating: rating,
    isPublic: isPublic,
    hasPhoto: hasPhoto,
    placeId: placeId,
    locationVerified: locationVerified,
  );

  @override
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  }) => _inner.sendFeedback(contentId: contentId, action: action);

  @override
  Future<void> recordImpressions(List<String> contentIds) =>
      _inner.recordImpressions(contentIds);
}

/// [n] bài feed, mỗi bài 2 ảnh mạng (URL riêng) — dùng để đếm số ảnh
/// đã build: tổng cộng `2n` ảnh, chỉ bài trong viewport (+ cacheExtent)
/// mới được build nếu list lazy đúng.
List<FeedPost> _networkPosts(int n) => List.generate(
  n,
  (i) => FeedPost(
    id: 'net_$i',
    authorName: 'Tác giả $i',
    authorHandle: '@tacgia$i',
    title: 'Bài $i',
    placeName: 'Địa điểm $i',
    address: 'Địa chỉ $i',
    category: 'Tham quan',
    createdAtLabel: 'Vừa xong',
    caption: 'Caption $i',
    rating: 4.5,
    reviewCount: 10,
    foodScore: 5,
    priceScore: 5,
    spaceScore: 5,
    serviceScore: 5,
    likeCount: i,
    comments: const [],
    accentColor: const Color(0xFF10A3FE),
    images: [
      'https://example.com/photos/post-$i-a.png',
      'https://example.com/photos/post-$i-b.png',
    ],
    authorAvatar: AppImages.woman3,
  ),
);

void main() {
  // Feed/Chat nay đọc bài + tin local từ SharedPreferences.
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() async {
    // Nạp font BeVietnamPro thật của app trước khi đo (font Ahem mặc
    // định của flutter test rộng hơn nhiều → tràn RenderFlex giả, xem
    // test/overflow_sweep_test.dart).
    final loader = FontLoader('BeVietnamPro')
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
    await loader.load();
  });

  group('ảnh lazy load + thumbnail (decode đúng cỡ hiển thị)', () {
    late Directory tempDir;
    late PathProviderPlatform previousPlatform;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('d4-perf-');
      previousPlatform = PathProviderPlatform.instance;
      PathProviderPlatform.instance =
          _FakePathProviderPlatform(tempDir.path);
    });

    tearDown(() async {
      PathProviderPlatform.instance = previousPlatform;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets(
        'AppImage mạng 162×112: decode một chiều memCacheWidth = 162, '
        'memCacheHeight null', (tester) async {
      // DPR mặc định của test là 3.0 → ép về 1.0 để số đo literal:
      // 162dp hiển thị = 162px decode.
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetDevicePixelRatio);
      final fakeHttp = _CountingHttpClient(pngBytes: _tinyPng);
      final testManager = CacheManager(
        Config(
          'd4MemCache',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      const url = 'https://example.com/photos/feed-1.png';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppImage(
              path: url,
              width: 162,
              height: 112,
              cacheManager: testManager,
            ),
          ),
        ),
      );
      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      // Kích thước tường minh 162×112 thắng constraints lỏng cả màn
      // hình của Scaffold (trước đây lấy constraints.maxWidth làm cỡ
      // khung nên decode tới trần 1600px). Chỉ decode MỘT chiều lớn
      // hơn: truyền cả hai chiều sẽ nén/kéo ảnh trước khi BoxFit.cover
      // crop, làm ảnh méo/mờ.
      expect(
        image.memCacheWidth,
        162,
        reason: 'ảnh 162dp phải decode đúng 162px (DPR 1.0), không full-res',
      );
      expect(
        image.memCacheHeight,
        isNull,
        reason: 'decode một chiều lớn hơn, chiều còn lại để null giữ tỉ lệ gốc',
      );
      expect(
        await _waitFor(
          tester,
          () async => fakeHttp.requestCount >= 1,
        ),
        isTrue,
      );
      await _drainCleanupTimer(tester);
    });

    testWidgets(
        'AppImage mạng hero width double.infinity × 260: decode một '
        'chiều memCacheWidth = rộng màn hình 800, memCacheHeight null',
        (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fakeHttp = _CountingHttpClient(pngBytes: _tinyPng);
      final testManager = CacheManager(
        Config(
          'd4MemCacheInf',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppImage(
              path: 'https://example.com/photos/hero.png',
              width: double.infinity,
              height: 260,
              cacheManager: testManager,
            ),
          ),
        ),
      );
      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      // Viewport test rộng 800 logical px, DPR 1.0: chiều infinity lấy
      // rộng màn hình, decode một chiều lớn hơn (800 > 260), không sàn
      // tối thiểu 1080 như trước.
      expect(image.memCacheWidth, 800);
      expect(
        image.memCacheHeight,
        isNull,
        reason: 'decode một chiều lớn hơn, chiều còn lại để null giữ tỉ lệ gốc',
      );
      await _drainCleanupTimer(tester);
    });

    testWidgets('AppImage: memCache tường minh thắng suy ra tự động',
        (tester) async {
      final fakeHttp = _CountingHttpClient(pngBytes: _tinyPng);
      final testManager = CacheManager(
        Config(
          'd4MemCacheExplicit',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppImage(
              path: 'https://example.com/photos/thumb.png',
              width: 162,
              height: 112,
              memCacheWidth: 50,
              memCacheHeight: 40,
              cacheManager: testManager,
            ),
          ),
        ),
      );
      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(image.memCacheWidth, 50);
      expect(image.memCacheHeight, 40);
      await _drainCleanupTimer(tester);
    });

    testWidgets(
        'AppImage asset 162×112: ResizeImage decode một chiều '
        'width 162, height null', (tester) async {
      // DPR mặc định của test là 3.0 → ép về 1.0 để số đo literal
      // (162dp = 162px decode, giống test mạng bên trên).
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppImage(
              path: 'assets/images/places/hanoi_lake.jpg',
              width: 162,
              height: 112,
            ),
          ),
        ),
      );
      // Chờ frame ảnh asset decode xong (trước đó frameBuilder còn hiện
      // placeholder nên Image thật chưa xuất hiện).
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );
      // Ảnh asset cũng phải decode đúng cỡ một chiều lớn hơn (162 > 112)
      // như ảnh mạng. Image.asset áp dụng cacheWidth bằng cách bọc
      // provider trong ResizeImage; height null để giữ tỉ lệ gốc.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is ResizeImage &&
              (w.image as ResizeImage).width == 162 &&
              (w.image as ResizeImage).height == null,
        ),
        findsWidgets,
      );
    });

    testWidgets('Feed: ảnh ngoài viewport chưa build, cuộn tới mới build',
        (tester) async {
      // Ảnh mạng qua AppImageCache mặc định → HttpOverrides giả để
      // không gọi mạng thật; thư mục cache fake đã set ở setUp.
      // (HttpOverrides.global chỉ có setter, đọc trạng thái cũ bằng
      // .current.)
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = _MockHttpOverrides();
      addTearDown(() {
        HttpOverrides.global = previousOverrides;
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _CountingFeedRepository(MockFeedRepository())
        ..postsOverride = _networkPosts(8); // tổng 16 ảnh
      await tester.pumpWidget(
        ProviderScope(
          overrides: [feedRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: FeedScreen()),
        ),
      );
      // Skeleton tối thiểu 600ms của FeedNotifier.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(repo.getForYouCalls, 1);
      expect(find.text('Địa điểm 0'), findsOneWidget);

      final initialBuilt =
          find.byType(CachedNetworkImage).evaluate().length;
      // TRƯỚC ĐÂY (nếu list render hết): 16 ảnh. Lazy đúng: chỉ ~2–3
      // bài đầu (+ cacheExtent 250px) được build → tối đa 6 ảnh.
      expect(initialBuilt, greaterThan(0));
      expect(
        initialBuilt,
        lessThan(16),
        reason: 'ảnh ngoài viewport chưa được build (lazy)',
      );

      // Cuộn xuống: ảnh phía dưới xuất hiện thêm. Chỉ kéo ListView
      // dọc của feed.
      await tester.drag(
        find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.vertical,
        ),
        // Thẻ bài khung ảnh 4:5 cao hơn trước: kéo xa hơn.
        const Offset(0, -2400),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Thẻ bài khung 4:5 mỗi bài chỉ build ảnh đầu của
      // PageView nên số ảnh trong viewport giữ nguyên; thay vào đó
      // kiểm chứng bài phía dưới chỉ xuất hiện sau khi cuộn tới.
      await tester.scrollUntilVisible(
        find.text('Địa điểm 5'),
        400,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.pump();
      expect(find.text('Địa điểm 5'), findsOneWidget);
      expect(
        find.byType(CachedNetworkImage).evaluate().length,
        lessThan(16),
        reason: 'cuộn tới đâu, ảnh build tới đó, vẫn lazy',
      );
      await _drainStaggerTimers(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kỷ niệm: SliverGrid chỉ build ảnh trong viewport',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final trip = Trip(
        id: 'trip_mem_20',
        title: 'Trip 20 kỷ niệm',
        dateRangeLabel: '01–03/12/2026',
        destinations: const ['Huế'],
        dayCount: 3,
        budgetLimitVnd: 10000000,
        inviteCode: 'ABC123',
        activities: const [],
        expenses: const [],
        members: const [],
        notes: const [],
        memoryLabels: List.generate(20, (i) => 'Kỷ niệm ${i + 1}'),
        galleryImages: const ['assets/images/places/hanoi_lake.jpg'],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tripListProvider.overrideWith(
              () => _StubTripNotifier([trip]),
            ),
            tripListLoadingProvider.overrideWith(
              () => TripListLoadingNotifier(false),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            // Tab "Kỷ niệm" lấy từ AppStrings theo locale — ép vi để
            // nhãn tab là tiếng Việt như app thật. Cần cả
            // supportedLocales (không có thì locale vi bị resolve về
            // en_US) như harness của test/overflow_sweep_test.dart.
            locale: const Locale('vi'),
            supportedLocales: AppStrings.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const TripDetailScreen(tripId: 'trip_mem_20'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Kỷ niệm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 20 ô kỷ niệm + 1 ảnh bìa hero = 21 AppImage nếu build hết
      // (GridView shrinkWrap cũ). SliverGrid lazy: chỉ ô trong viewport
      // (+ cacheExtent) được build.
      final initialBuilt = find.byType(AppImage).evaluate().length;
      expect(initialBuilt, greaterThan(1));
      expect(
        initialBuilt,
        lessThan(21),
        reason: 'ảnh kỷ niệm ngoài viewport chưa được build (lazy)',
      );

      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -900),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final afterScroll = find.byType(AppImage).evaluate().length;
      expect(
        afterScroll,
        greaterThan(initialBuilt),
        reason: 'cuộn tới đâu, ảnh kỷ niệm build tới đó',
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('feed không tải lại khi chuyển nhánh shell', () {
    testWidgets(
        'chuyển nhánh shell rồi quay lại không reload, '
        'refresh tường minh mới reload', (tester) async {
      // Viewport điện thoại thật + theme/locale như harness của
      // test/overflow_sweep_test.dart (theme mặc định của test dùng
      // font Ahem → tràn giả 2px ở thẻ Top tích cực của tab Bạn bè).
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _CountingFeedRepository(MockFeedRepository())
        ..postsOverride = _networkPosts(3);
      final container = ProviderContainer(
        overrides: [feedRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final harnessKey = GlobalKey<_FeedTabSwitchHarnessState>();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            locale: const Locale('vi'),
            supportedLocales: AppStrings.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: _FeedTabSwitchHarness(key: harnessKey),
          ),
        ),
      );
      // Tải lần đầu (skeleton tối thiểu 600ms).
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(repo.getForYouCalls, 1);
      expect(find.text('Địa điểm 0'), findsOneWidget);

      // Feed chỉ một dòng, không tab Bạn bè/Dành cho bạn và không còn
      // chip lọc để bấm.
      // Locale vi: tiêu đề là 'Bảng tin'.
      expect(find.text('Bảng tin'), findsOneWidget);
      expect(find.text('Bạn bè'), findsNothing);
      expect(find.text('Dành cho bạn'), findsNothing);

      // Chuyển nhánh shell (Feed dispose hẳn) rồi quay lại: provider
      // phải sống (keepAlive) nên không tải lại, bài cũ còn nguyên.
      harnessKey.currentState!.showFeed(false);
      await tester.pump();
      expect(find.byType(FeedScreen), findsNothing);
      harnessKey.currentState!.showFeed(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(
        repo.getForYouCalls,
        1,
        reason: 'quay lại tab Feed không được gọi lại API feed',
      );
      expect(find.text('Địa điểm 0'), findsOneWidget);

      // NHƯNG refresh tường minh vẫn tải lại (pull-to-refresh / load()).
      await container.read(feedProvider.notifier).load();
      await tester.pump(const Duration(milliseconds: 700));
      expect(repo.getForYouCalls, 2);

      // Đăng bài mới: prepend vào state, không tải lại toàn bộ feed.
      await container.read(feedProvider.notifier).createPost(
            authorName: 'Tùng',
            placeName: 'Hồ Hoàn Kiếm',
            address: 'Hà Nội',
            category: 'Tham quan',
            caption: 'Bài mới',
          );
      await tester.pump();
      expect(repo.getForYouCalls, 2);
      await _drainStaggerTimers(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('tile bản đồ cache đĩa + retry + banner thử lại', () {
    late Directory tempDir;
    late PathProviderPlatform previousPlatform;
    late _CountingHttpClient fakeHttp;
    late CacheManager testManager;

    setUp(() async {
      // Xóa cache ảnh trong bộ nhớ giữa các test này: mỗi test dùng URL
      // tile riêng, nhưng ImageProvider so sánh bằng URL nên ảnh tile
      // của test trước vẫn có thể được phục vụ từ imageCache mà không
      // qua provider (đếm request sẽ sai).
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      tempDir = await Directory.systemTemp.createTemp('d4-tiles-');
      previousPlatform = PathProviderPlatform.instance;
      PathProviderPlatform.instance =
          _FakePathProviderPlatform(tempDir.path);
    });

    tearDown(() async {
      PathProviderPlatform.instance = previousPlatform;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    /// Resolve 1 tile qua provider (đợi IO thật trong `runAsync` xen kẽ
    /// `pump()` để listener của ImageStream kịp nhận ảnh).
    Future<ui.Image> resolveTile(
      WidgetTester tester,
      ImageProvider provider,
    ) async {
      final completer = Completer<ui.Image>();
      final stream = provider.resolve(const ImageConfiguration());
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          if (!completer.isCompleted) completer.complete(info.image);
          stream.removeListener(listener);
        },
        onError: (Object e, StackTrace? s) {
          if (!completer.isCompleted) completer.completeError(e, s);
          stream.removeListener(listener);
        },
        // Lỗi tile là kết quả mong đợi ở test fail-all: chỉ giao cho
        // onError, KHÔNG báo lên FlutterError (mặc định reportErrors:
        // true sẽ khiến framework coi lỗi ảnh là lỗi test và fail ngay).
        reportErrors: false,
      );
      stream.addListener(listener);
      for (var i = 0; i < 30 && !completer.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        // Pump CÓ duration để đồng hồ fake tiến (timer retry 10ms của
        // provider chạy trên fake timer).
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(
        completer.isCompleted,
        isTrue,
        reason: 'tile phải resolve xong (thành công hoặc lỗi rõ ràng)',
      );
      return completer.future;
    }

    testWidgets('tile lỗi 2 lần rồi thành công: retry đủ 3 lần',
        (tester) async {
      fakeHttp = _CountingHttpClient(pngBytes: _tinyPng, failFirst: 2);
      testManager = CacheManager(
        Config(
          'd4TileRetry',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      final provider = CachedTileProvider(
        cacheManager: testManager,
        retryDelay: const Duration(milliseconds: 10),
      );
      final layer = TileLayer(
        urlTemplate: 'https://tiles.example.com/{z}/{x}/{y}.png',
      );
      final image = await resolveTile(
        tester,
        provider.getImage(const TileCoordinates(1, 2, 3), layer),
      );
      expect(image.width, 1);
      // TRƯỚC ĐÂY (NetworkTileProvider): lỗi lần đầu là tile lỗi luôn,
      // không retry. Nay: 2 lần 500 + 1 lần 200 = đúng 3 request.
      expect(fakeHttp.requestCount, 3);
      expect(tester.takeException(), isNull);
      await _drainCleanupTimer(tester);
    });

    testWidgets('tile đã cache trên đĩa: tải lại không gọi mạng nữa',
        (tester) async {
      fakeHttp = _CountingHttpClient(pngBytes: _tinyPng, failFirst: 2);
      testManager = CacheManager(
        Config(
          'd4TileCache',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      final provider = CachedTileProvider(
        cacheManager: testManager,
        retryDelay: const Duration(milliseconds: 10),
      );
      final layer = TileLayer(
        urlTemplate: 'https://tiles.example.com/{z}/{x}/{y}.png',
      );
      // Tọa độ tile RIÊNG của test này (khác test retry bên trên) để
      // không bị imageCache của Flutter phục vụ ảnh từ test trước.
      const coords = TileCoordinates(4, 5, 6);
      await resolveTile(tester, provider.getImage(coords, layer));
      expect(fakeHttp.requestCount, 3);

      // Xóa cache ảnh trong bộ nhớ: lần 2 mà vẫn hiện ảnh thì chỉ có
      // thể là đọc từ file đĩa (giống cách chứng minh của cache ảnh đĩa).
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      // Đọc cache đĩa bằng `_awaitRealIo`, KHÔNG `await runAsync` trực
      // tiếp (xem ghi chú ở helper — đã từng treo ở đây).
      final cached = await _awaitRealIo(
        tester,
        () => testManager.getFileFromCache(
          'https://tiles.example.com/6/4/5.png',
        ),
      );
      expect(cached, isNotNull, reason: 'tile phải có file cache trên đĩa');

      await resolveTile(tester, provider.getImage(coords, layer));
      expect(
        fakeHttp.requestCount,
        3,
        reason: 'tile đã cache trên đĩa thì tải lại không gọi mạng nữa',
      );
      await _drainCleanupTimer(tester);
    });

    testWidgets('tile lỗi hết lượt retry: hết 3 lần mới báo lỗi',
        (tester) async {
      fakeHttp = _CountingHttpClient(pngBytes: _tinyPng, failAll: true);
      testManager = CacheManager(
        Config(
          'd4TileFail',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      final provider = CachedTileProvider(
        cacheManager: testManager,
        retryDelay: const Duration(milliseconds: 10),
      );
      final layer = TileLayer(
        urlTemplate: 'https://tiles.example.com/{z}/{x}/{y}.png',
      );
      var threw = false;
      // Lỗi tile là kết quả mong đợi nên chạy trong zone guard: cùng
      // lỗi 500 đó còn thoát ra zone dưới dạng uncaught (xem ghi chú ở
      // `_collectUncaughtErrors`) — thu lại và assert đúng loại.
      final uncaught = await _collectUncaughtErrors(() async {
        try {
          await resolveTile(
            tester,
            // Tọa độ tile RIÊNG của test này (xem chú thích ở test cache).
            provider.getImage(const TileCoordinates(7, 8, 9), layer),
          );
        } catch (_) {
          threw = true;
        }
        expect(threw, isTrue);
        expect(
          fakeHttp.requestCount,
          3,
          reason: 'tile lỗi phải thử đúng 3 lần (maxRetries) rồi mới báo lỗi',
        );
        await _drainCleanupTimer(tester);
      });
      expect(
        uncaught,
        everyElement(isA<HttpException>()),
        reason: 'mọi lỗi uncaught thu được phải là lỗi tile 500 mong đợi',
      );
    });

    testWidgets('MapScreen: tile lỗi → banner + Thử lại tải lại được',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      fakeHttp = _CountingHttpClient(pngBytes: _tinyPng, failAll: true);
      testManager = CacheManager(
        Config(
          'd4MapTiles',
          fileService: HttpFileService(httpClient: fakeHttp),
        ),
      );
      // Tile lỗi là kết quả mong đợi ở nửa đầu test nên chạy trong zone
      // guard (xem ghi chú ở `_collectUncaughtErrors`): lỗi 500 thoát
      // ra zone dưới dạng uncaught dù banner đã xử lý đúng.
      final uncaught = await _collectUncaughtErrors(() async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: MapScreen(
                tileProvider: CachedTileProvider(
                  cacheManager: testManager,
                  retryDelay: const Duration(milliseconds: 10),
                ),
              ),
            ),
          ),
        );
        // Chờ mock provider tải xong + tile thử hết 3 lượt rồi báo lỗi.
        final bannerShown = await _waitFor(
          tester,
          () async =>
              find.textContaining('Không tải được bản đồ').evaluate().isNotEmpty,
        );
        expect(
          bannerShown,
          isTrue,
          reason: 'tile lỗi phải hiện banner "Không tải được bản đồ"',
        );
        expect(find.text('Retry'), findsOneWidget);
        final requestsBeforeRetry = fakeHttp.requestCount;
        expect(
          requestsBeforeRetry,
          greaterThanOrEqualTo(3),
          reason: 'mỗi tile lỗi phải retry 3 lần trước khi báo lỗi',
        );

        // Bật mạng lại rồi bấm Thử lại: tile được tải lại thật.
        fakeHttp.failAll = false;
        await tester.tap(find.text('Retry'));
        await tester.pump();
        final retried = await _waitFor(
          tester,
          () async => fakeHttp.requestCount > requestsBeforeRetry,
        );
        expect(
          retried,
          isTrue,
          reason: 'bấm Thử lại phải tải lại tile (request tăng)',
        );
        expect(
          find.textContaining('Không tải được bản đồ'),
          findsNothing,
          reason: 'tile tải lại được thì banner phải biến mất',
        );
        expect(tester.takeException(), isNull);
        await _drainCleanupTimer(tester);
      });
      expect(
        uncaught,
        everyElement(isA<HttpException>()),
        reason: 'mọi lỗi uncaught thu được phải là lỗi tile 500 mong đợi',
      );
    });
  });

  group('app start nhanh, lazy init', () {
    testWidgets(
        'khởi tạo nặng treo mãi: frame đầu vẫn hiện splash, hết 6s vẫn về màn chính',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'skipped_login': true,
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(_HangingAuthRepo()),
          ],
          child: const TravelPlannerApp(),
        ),
      );
      // Frame đầu đã có splash ngay (Grunt + tên app) mà KHÔNG
      // chờ restoreSession — khởi tạo nặng (mock treo mãi) chạy sau
      // frame đầu, không chặn frame đầu.
      expect(find.byType(GruntMascot), findsOneWidget);
      expect(find.text('TravelPlanner'), findsOneWidget);

      // Hết timeout 6s của splash: vẫn rời splash về màn chính (/home,
      // chế độ khách vì skipped_login) dù khởi tạo nặng chưa xong.
      // Hành vi timeout không đổi so với trước đây.
      await tester.pump(const Duration(seconds: 7));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      expect(find.text('TravelPlanner'), findsNothing);
      expect(find.text('Feed'), findsOneWidget);
      await _drainStaggerTimers(tester);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Auth repo giả: `restoreSession()` treo mãi (giả lập backend không
/// trả lời) để chứng minh app không chờ khởi tạo nặng mới hiện frame
/// đầu / rời splash (theo mẫu `_FakeAuthRepo` trong
/// `test/splash_session_restore_test.dart`).
class _HangingAuthRepo implements AuthRepository {
  @override
  Future<User?> restoreSession() => Completer<User?>().future;

  @override
  Future<bool> hasStoredToken() async => true;

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<User> loginWithGoogle() => throw UnimplementedError();

  @override
  Future<User> loginWithApple() => throw UnimplementedError();

  @override
  Future<void> logout() async {}
}

/// Harness giả lập chuyển nhánh shell: đổi child giữa [FeedScreen] và
/// một màn giả, trong cùng một [ProviderScope] — giống hệt chuyển tab
/// dưới rồi quay lại (widget Feed bị dispose, provider phải sống).
class _FeedTabSwitchHarness extends StatefulWidget {
  const _FeedTabSwitchHarness({super.key});

  @override
  State<_FeedTabSwitchHarness> createState() =>
      _FeedTabSwitchHarnessState();
}

class _FeedTabSwitchHarnessState extends State<_FeedTabSwitchHarness> {
  bool _showFeed = true;

  void showFeed(bool value) => setState(() => _showFeed = value);

  @override
  Widget build(BuildContext context) {
    if (!_showFeed) {
      return const Scaffold(
        body: Center(child: Text('MÀN GIẢ (nhánh khác)')),
      );
    }
    return const FeedScreen();
  }
}

/// Notifier trip cố định cho test (theo mẫu
/// `test/story_photo_map_sheet_test.dart`).
class _StubTripNotifier extends TripNotifier {
  _StubTripNotifier(this._trips);

  final List<Trip> _trips;

  @override
  List<Trip> build() => _trips;
}

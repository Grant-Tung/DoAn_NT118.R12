import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/shared/widgets/app_image.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// Đợt 3 — C10: cache ảnh đĩa.
///
/// Vòng trước bỏ `cached_network_image` vì test không mock HTTP nên widget
/// sẽ gọi mạng thật (treo/flaky) + không kiểm chứng được cache đĩa trên VM.
/// Lần này thử lại đúng cách: [AppImage] nhận `cacheManager` riêng, test
/// chích `CacheManager` với `HttpFileService` dùng HTTP client giả đếm
/// request, thư mục cache thật trên đĩa (`Directory.systemTemp`).
///
/// Chứng minh cache đĩa (không phải cache bộ nhớ của Flutter):
/// sau lần tải đầu, test xóa sạch `PaintingBinding.imageCache` rồi bơm lại
/// widget mới với cùng URL — nếu lần 2 vẫn không gọi mạng thì ảnh chỉ có
/// thể đến từ file đĩa (đồng thời assert file cache tồn tại trên đĩa).
/// Nếu file này flaky (fail không ổn định) thì C10 phải dừng theo task.
///
/// Cơ chế chờ trong widget test (rút ra bằng thực nghiệm 2026-12-06):
/// body `testWidgets` chạy trong fake-async zone — các bước async chứa
/// IO thật (đọc/ghi file đĩa của `flutter_cache_manager`) KHÔNG tiến
/// triển khi chỉ `pump()`; chúng chỉ chạy trong `tester.runAsync()`.
/// Vì vậy mỗi lần chờ đều xen kẽ `runAsync(Future.delayed 200ms)` +
/// `pump()` cho tới khi điều kiện đạt. `CacheStore` còn đặt một Timer
/// dọn dẹp 10 giây (fake timer) sau mỗi lần đọc cache nên cuối mỗi test
/// phải `pump(Duration(seconds: 11))` để timer đó cháy hết, nếu không
/// framework báo "A Timer is still pending" ở post-test.

/// PNG 1x1 trong suốt, hợp lệ để Flutter decode trong test.
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// HTTP client giả: đếm mọi request, trả PNG thật cho URL thường,
/// 404 cho URL chứa `/missing.png`. Không chạm mạng thật.
class _CountingHttpClient extends http.BaseClient {
  _CountingHttpClient({required this.pngBytes});

  final Uint8List pngBytes;
  int requestCount = 0;
  final List<String> requestedUrls = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    requestedUrls.add(request.url.toString());
    if (request.url.path.contains('missing.png')) {
      return http.StreamedResponse(const Stream.empty(), 404,
          request: request);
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

/// `path_provider` thật cần plugin nền tảng (không có trong `flutter test`)
/// nên fake cả `getTemporaryDirectory()` (file ảnh cache) lẫn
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

void main() {
  late Directory tempDir;
  late _CountingHttpClient fakeHttp;
  late CacheManager testManager;
  late PathProviderPlatform previousPlatform;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('c10-image-cache-');
    previousPlatform = PathProviderPlatform.instance;
    PathProviderPlatform.instance =
        _FakePathProviderPlatform(tempDir.path);
    fakeHttp = _CountingHttpClient(pngBytes: _tinyPng);
    testManager = CacheManager(
      Config(
        'c10TestCache',
        fileService: HttpFileService(httpClient: fakeHttp),
      ),
    );
  });

  tearDown(() async {
    PathProviderPlatform.instance = previousPlatform;
    // KHÔNG gọi testManager.emptyCache() ở đây: nó treo trong tearDown
    // (chuỗi async của CacheStore kẹt sau khi testWidgets kết thúc).
    // Mỗi test dùng thư mục tạm riêng nên xóa thư mục là đủ — file cache
    // + JSON metadata đều nằm trong đó.
    // Windows: file cache có thể vẫn bị khóa lúc tearDown chạy (handle
    // của CacheManager chưa nhả) → PathAccessException làm fail test
    // trên PC dù app chạy bình thường. Thử xóa lại sau 100ms, vẫn lỗi
    // thì bỏ qua — thư mục tạm của hệ thống tự dọn sau.
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        try {
          await tempDir.delete(recursive: true);
        } on FileSystemException {
          // Bỏ qua: thư mục tạm mồ côi, OS tự dọn.
        }
      }
    }
  });

  /// Xen kẽ cửa sổ async thật (`runAsync`) và `pump()` cho tới khi
  /// [condition] đúng hoặc hết lượt. Trả về true nếu điều kiện đạt.
  /// Mỗi lượt ≈ 200ms thời gian thật (đủ cho 1 bước IO đĩa + HTTP giả).
  Future<bool> waitFor(
    WidgetTester tester,
    Future<bool> Function() condition, {
    int rounds = 20,
  }) async {
    for (var i = 0; i < rounds; i++) {
      if (await tester.runAsync(condition) ?? false) return true;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    return (await tester.runAsync(condition)) ?? false;
  }

  /// Chờ số request HTTP đạt [expected] (tải qua mạng đã bắt đầu).
  Future<bool> waitForRequests(WidgetTester tester, int expected) =>
      waitFor(tester, () async => fakeHttp.requestCount >= expected);

  /// Kiểm tra file cache trên đĩa (phải chạy trong `runAsync` vì
  /// `getFileFromCache` đọc file JSON metadata + kiểm tra file thật).
  Future<bool> isCached(String url) =>
      testManager.getFileFromCache(url).then((f) => f != null);

  /// Chờ cho tới khi file cache của [url] xuất hiện trên đĩa.
  Future<bool> waitForCached(WidgetTester tester, String url) =>
      waitFor(tester, () => isCached(url));

  /// Cho timer dọn dẹp 10 giây của `CacheStore` cháy hết trước khi test
  /// kết thúc (tránh lỗi post-test "A Timer is still pending").
  Future<void> drainCleanupTimer(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 11));
  }

  /// Bơm widget rồi chờ tải xong: đủ request như [expectRequests] và file
  /// cache đã ghi đĩa. Thêm vài lượt để decode ảnh hoàn tất.
  Future<void> pumpAppImage(
    WidgetTester tester,
    String url, {
    required int expectRequests,
    double width = 120,
    double height = 120,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppImage(
            path: url,
            width: width,
            height: height,
            cacheManager: testManager,
          ),
        ),
      ),
    );
    expect(await waitForRequests(tester, expectRequests), isTrue,
        reason: 'tải ảnh $url phải gọi mạng đủ $expectRequests lần');
    expect(await waitForCached(tester, url), isTrue,
        reason: 'phải có file cache trên đĩa cho $url');
    // Thêm thời gian để decode ảnh xong trong real zone.
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  }

  testWidgets('lần tải thứ 2 không gọi mạng nữa (cache hit trên đĩa)',
      (tester) async {
    const url = 'https://example.com/photos/feed-1.png';

    // Lần 1: phải gọi mạng đúng 1 lần.
    await pumpAppImage(tester, url, expectRequests: 1);
    expect(fakeHttp.requestCount, 1,
        reason: 'lần tải đầu phải tải qua mạng');
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsNothing);

    // File cache phải tồn tại thật trên đĩa (không chỉ trong bộ nhớ).
    final cached = await tester.runAsync(
      () => testManager.getFileFromCache(url),
    );
    expect(cached, isNotNull, reason: 'phải có file cache trên đĩa');
    // File IO thật cũng phải chạy trong runAsync (xem chú thích đầu file).
    final existsOnDisk =
        await tester.runAsync(() => cached!.file.exists());
    final sizeOnDisk =
        await tester.runAsync(() => cached!.file.length());
    expect(existsOnDisk, isTrue);
    expect(sizeOnDisk, _tinyPng.length);

    // Xóa sạch cache ảnh trong bộ nhớ của Flutter: lần 2 mà vẫn hiện ảnh
    // thì chỉ có thể là đọc từ file đĩa, không phải nhờ ImageCache.
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    // Lần 2: widget mới hoàn toàn, cùng URL, cùng manager. Không chờ
    // thêm request (sẽ không có) — chỉ cho đủ thời gian để nếu có tải
    // lại thì request đã kịp xảy ra, rồi assert vẫn 1.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppImage(
            path: url,
            width: 120,
            height: 120,
            cacheManager: testManager,
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(fakeHttp.requestCount, 1,
        reason: 'lần tải thứ 2 phải đọc từ đĩa, không gọi mạng nữa');
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsNothing);
    await drainCleanupTimer(tester);
  });

  testWidgets('URL khác nhau tải riêng, URL đã cache không tải lại',
      (tester) async {
    const urlA = 'https://example.com/photos/a.png';
    const urlB = 'https://example.com/photos/b.png';

    await pumpAppImage(tester, urlA, expectRequests: 1);
    expect(fakeHttp.requestCount, 1);
    await pumpAppImage(tester, urlB, expectRequests: 2);
    expect(fakeHttp.requestCount, 2);

    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    // Tải lại cả 2 URL đã cache: không được gọi mạng thêm lần nào.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppImage(
                path: urlA,
                width: 120,
                height: 120,
                cacheManager: testManager,
              ),
              AppImage(
                path: urlB,
                width: 120,
                height: 120,
                cacheManager: testManager,
              ),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(fakeHttp.requestCount, 2,
        reason: 'cả 2 URL đều đã nằm trên đĩa');
    await drainCleanupTimer(tester);
  });

  testWidgets('ảnh lỗi 404 vẫn hiện placeholder thật, không treo test',
      (tester) async {
    const url = 'https://example.com/photos/missing.png';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppImage(
            path: url,
            width: 120,
            height: 120,
            cacheManager: testManager,
          ),
        ),
      ),
    );
    expect(await waitForRequests(tester, 1), isTrue,
        reason: 'ảnh lỗi vẫn phải thử tải 1 lần qua mạng');
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(fakeHttp.requestCount, 1);
    // Không hiện ô báo lỗi cuối cùng (chỉ hiện khi asset fallback cũng
    // thiếu): ảnh lỗi phải fallback về ảnh thật.
    expect(find.byIcon(Icons.image_outlined), findsNothing);
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    // Ảnh lỗi không được cache thành công rồi hiện sai ở lần sau.
    final cached = await tester.runAsync(
      () => testManager.getFileFromCache(url),
    );
    expect(cached, isNull);
    await drainCleanupTimer(tester);
  });

  testWidgets('avatar dùng cùng cache đĩa qua AppAvatar', (tester) async {
    const url = 'https://example.com/photos/avatar-1.png';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppAvatar(
            name: 'Tùng',
            imagePath: url,
            cacheManager: testManager,
          ),
        ),
      ),
    );
    expect(await waitForRequests(tester, 1), isTrue);
    expect(await waitForCached(tester, url), isTrue);
    expect(find.byType(CachedNetworkImage), findsOneWidget);

    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppAvatar(
            name: 'Tùng',
            imagePath: url,
            cacheManager: testManager,
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(fakeHttp.requestCount, 1,
        reason: 'avatar tải lại cùng URL phải đọc từ đĩa');
    await drainCleanupTimer(tester);
  });

  testWidgets('ảnh asset local không chạm mạng', (tester) async {
    // Dùng chính ảnh fallback làm asset local.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppImage(path: 'assets/images/places/hanoi_lake.jpg'),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    expect(tester.takeException(), isNull);
    expect(fakeHttp.requestCount, 0);
    expect(find.byType(CachedNetworkImage), findsNothing);
  });
}

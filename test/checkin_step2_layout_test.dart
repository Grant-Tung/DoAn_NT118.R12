import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/checkin/presentation/checkin_screen.dart';

/// Check-in bước 2: ảnh preview to lên, mini-map chỉ còn dải
/// nhỏ. Harness rút gọn từ test/wave2_checkin_auth_quest_test.dart
/// (mock prefs/secure storage, font BeVietnamPro thật).
///
/// Số đo trước sửa (đo bằng tester.getSize): mini-map cao 120px, ảnh
/// preview 189px (360x800) / 259px (392x851) / 72px (320x700).
/// Sau sửa: map 96px; ảnh to lên nhờ gọn header, ô chọn điểm, banner
/// GPS, các khoảng đệm và thanh đáy.
///
/// Lưu ý: khi GPS tắt, banner fallback "Không lấy được vị trí GPS"
/// (~80px) vẫn hiện theo thiết kế nên ảnh không thể đạt 40% màn hình
/// ở 360x800 — ngưỡng 40% chỉ assert ở biến thể GPS-bật (đúng điều
/// kiện máy thật user chụp: có GPS, banner ẩn, hàng xác thực 1 dòng).

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

class _InMemorySecureStorage implements SecureStorageService {
  String? _access;
  String? _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> clearTokens() async {
    _access = null;
    _refresh = null;
  }
}

GoRouter _router(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(path: '/checkin', builder: (_, _) => const CheckinScreen()),
    GoRoute(
      path: '/camera',
      builder: (_, _) =>
          const Scaffold(body: Center(child: Text('Camera'))),
    ),
  ],
);

Widget _wrap(String location, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(const AuthState()),
      ),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: _router(location),
    ),
  );
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _loadAppFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
  await loader.load();
}

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

/// Đi từ bước 1 sang bước 2 check-in bằng cách chạm địa điểm đầu tiên.
Future<void> _goToCheckinStep2(WidgetTester tester) async {
  final firstPlace = find.byType(ListTile).first;
  await tester.tap(firstPlace);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

/// Mini-map bước 2: FlutterMap duy nhất trên màn (bước 1 không còn).
Finder _miniMapFinder() => find.byType(FlutterMap);

/// Ảnh preview bước 2: ClipRRect bo 20 (mini-map bo 16 nên tách được).
Finder _photoFinder() => find.byWidgetPredicate(
  (w) => w is ClipRRect && w.borderRadius == BorderRadius.circular(20),
);

void _installGeolocatorMock({required bool gpsOn}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (MethodCall call) async {
          switch (call.method) {
            case 'checkPermission':
              // 0 = denied, 2 = whileInUse.
              return gpsOn ? 2 : 0;
            case 'isLocationServiceEnabled':
              return gpsOn;
            case 'getCurrentPosition':
              if (!gpsOn) {
                throw PlatformException(code: 'PERMISSION_DENIED');
              }
              // Vị trí mock ngay Hồ Hoàn Kiếm (tâm mặc định của màn).
              return <String, dynamic>{
                'latitude': 21.0278,
                'longitude': 105.8342,
                'accuracy': 10.0,
                'altitude': 0.0,
                'heading': 0.0,
                'speed': 0.0,
                'timestamp': 1700000000000,
              };
            default:
              return null;
          }
        },
      );
}

void main() {
  setUpAll(_loadAppFonts);

  // Mặc định: GPS tắt (theo wave2_checkin_auth_quest) — fallback hiện
  // ra, màn hình không kẹt ở "Đang xác thực...". Test GPS-bật tự cài
  // lại mock của nó.
  setUp(() => _installGeolocatorMock(gpsOn: false));
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator'),
          null,
        );
  });

  group('Chunk 6 — checkin buoc 2: anh to, map nho (GPS tat)', () {
    for (final size in [const Size(360, 800), const Size(392, 851)]) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('map <= 120, map < anh, anh >= 35% man hinh [$label]', (
        tester,
      ) async {
        await _setViewport(tester, size);
        final prefs = await _mockPrefs();
        await tester.pumpWidget(_wrap('/checkin', prefs));
        await _pumpSettled(tester);
        await _goToCheckinStep2(tester);
        await _pumpSettled(tester);

        expect(_miniMapFinder(), findsOneWidget);
        expect(_photoFinder(), findsOneWidget);
        final mapH = tester.getSize(_miniMapFinder()).height;
        final photoH = tester.getSize(_photoFinder()).height;
        // ignore: avoid_print
        print('checkin step2 GPS-tat [$label]: map=$mapH photo=$photoH');

        expect(mapH, lessThanOrEqualTo(120), reason: 'Mini-map quá cao');
        expect(mapH, lessThan(photoH), reason: 'Ảnh phải to hơn mini-map');
        expect(
          photoH,
          greaterThanOrEqualTo(size.height * 0.35),
          reason: 'Ảnh preview phải chiếm >= 35% chiều cao màn hình '
              '(GPS tắt, banner fallback vẫn hiện)',
        );

        // Giữ nguyên các thành phần bước 2: banner GPS + nút đo lại,
        // nhãn vị trí trên map, sao đánh giá, caption, nút Tiếp tục.
        expect(find.text('Kiểm tra lại'), findsOneWidget);
        expect(
          find.text('Vị trí địa điểm (chưa có GPS)'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Không lấy được vị trí GPS'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.star_rounded), findsWidgets);
        expect(find.text('Nói gì đó về ảnh này...'), findsOneWidget);
        expect(find.text('Tiếp tục'), findsOneWidget);
        expect(
          find.text('Sao thưởng theo mức xác thực, tối đa 50 sao/ngày'),
          findsOneWidget,
        );
      });
    }

    testWidgets('man hep 320x700: map nho hon anh, khong vo layout', (
      tester,
    ) async {
      // Màn hẹp: chỉ assert map < ảnh (không ép % — toàn bộ chrome
      // bước 2 vẫn giữ nguyên nên ảnh không thể đạt 35% ở 700px cao).
      await _setViewport(tester, const Size(320, 700));
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap('/checkin', prefs));
      await _pumpSettled(tester);
      await _goToCheckinStep2(tester);
      await _pumpSettled(tester);

      final mapH = tester.getSize(_miniMapFinder()).height;
      final photoH = tester.getSize(_photoFinder()).height;
      // ignore: avoid_print
      print('checkin step2 GPS-tat [320x700]: map=$mapH photo=$photoH');
      expect(mapH, lessThanOrEqualTo(120));
      expect(mapH, lessThan(photoH));
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.text('Kiểm tra lại'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Chunk 6 — checkin buoc 2: anh >= 40% man hinh (GPS bat)', () {
    testWidgets('360x800 GPS bat: banner an, anh >= 40%', (tester) async {
      _installGeolocatorMock(gpsOn: true);
      await _setViewport(tester, const Size(360, 800));
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap('/checkin', prefs));
      await _pumpSettled(tester);
      await _goToCheckinStep2(tester);
      await _pumpSettled(tester);

      expect(_miniMapFinder(), findsOneWidget);
      expect(_photoFinder(), findsOneWidget);
      final mapH = tester.getSize(_miniMapFinder()).height;
      final photoH = tester.getSize(_photoFinder()).height;
      // ignore: avoid_print
      print('checkin step2 GPS-bat [360x800]: map=$mapH photo=$photoH');

      expect(mapH, lessThanOrEqualTo(120), reason: 'Mini-map quá cao');
      expect(mapH, lessThan(photoH), reason: 'Ảnh phải to hơn mini-map');
      expect(
        photoH,
        greaterThanOrEqualTo(800 * 0.40),
        reason: 'Ảnh preview phải chiếm >= 40% chiều cao màn hình '
            'khi GPS bật (banner fallback ẩn)',
      );

      // Banner fallback GPS phải ẩn khi có vị trí; nút Tiếp tục còn.
      expect(find.textContaining('Không lấy được vị trí GPS'), findsNothing);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsWidgets);
    });
  });
}

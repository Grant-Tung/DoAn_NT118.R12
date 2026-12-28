import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/core/theme/app_colors.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/auth/presentation/auth_screen.dart';
import 'package:travelplanner/features/checkin/presentation/checkin_screen.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/onboarding/presentation/onboarding_screen.dart';
import 'package:travelplanner/features/quest/application/quest_provider.dart';
import 'package:travelplanner/features/quest/data/quest_models.dart';
import 'package:travelplanner/features/quest/presentation/quest_builder_screen.dart';
import 'package:travelplanner/features/quest/presentation/quest_screen.dart';
import 'package:travelplanner/shared/widgets/animated_widgets.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';

/// Check-in 2 bước, Auth/onboarding, Quest.
/// Rà tràn ở 3 viewport 360x800 / 392x851 / 320x700 + hành vi validate
/// quan trọng (lỗi auth ngắn gọn, check-in không hiện "+10 sao", sao
/// thành công lấy từ server, skeleton/empty state, hint khi sai đáp án).

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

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

class _FakeQuestNotifier extends QuestNotifier {
  _FakeQuestNotifier(this._state);
  final QuestState _state;
  @override
  QuestState build() => _state;
}

/// Secure storage trong bộ nhớ (theo mẫu test/auth_admin_login_test.dart).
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

/// Repo auth luôn ném lỗi mạng — để kiểm tra lỗi đăng nhập rút gọn.
class _ThrowingAuthRepo extends MockAuthRepository {
  _ThrowingAuthRepo(super.storage);

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/v1/api/auth/login'),
      type: DioExceptionType.connectionError,
    );
  }
}

/// Đếm số lần gọi createCheckin + làm chậm để kiểm tra chống bấm 2 lần.
class _CountingFeedRepo extends MockFeedRepository {
  int createCheckinCalls = 0;

  @override
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
    String? placeId,
    bool locationVerified = false,
  }) async {
    createCheckinCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return 1;
  }
}

GoRouter _router(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/checkin',
      builder: (_, _) => const CheckinScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (_, _) => const OnboardingScreen(),
    ),
    GoRoute(path: '/auth', builder: (_, _) => const AuthScreen()),
    GoRoute(
      path: '/quests',
      builder: (_, _) => const QuestListScreen(),
    ),
    GoRoute(
      path: '/quest-builder',
      builder: (_, _) => const QuestBuilderScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (_, _) =>
          const Scaffold(body: Center(child: Text('Home'))),
    ),
    GoRoute(
      path: '/camera',
      builder: (_, _) =>
          const Scaffold(body: Center(child: Text('Camera'))),
    ),
  ],
);

Widget _wrap(
  String location,
  SharedPreferences prefs, {
  // `Override` không export từ flutter_riverpod 3.5 nên dùng dynamic.
  List<dynamic> extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      // Secure storage trong bộ nhớ: FlutterSecureStorage thật gọi
      // MethodChannel treo trong flutter test (vd refreshUser() sau
      // check-in sẽ treo mãi nếu dùng storage thật).
      secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(const AuthState()),
      ),
      ...extraOverrides,
    ],
    child: MaterialApp.router(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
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

final _overflowRe =
    RegExp(r'A RenderFlex overflowed by (\d+) pixels on the (right|bottom)');

List<String> _overflowLines(String text) {
  final flat = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ');
  return _overflowRe
      .allMatches(flat)
      .map(
        (m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
            'on the ${m.group(2)}.',
      )
      .toList();
}

/// Thu lỗi tràn RenderFlex trong một đoạn pump (theo mẫu
/// test/overflow_sweep_test.dart).
class _OverflowWatch {
  _OverflowWatch(this.tester);
  final WidgetTester tester;
  final List<String> found = [];
  FlutterExceptionHandler? _old;

  void start() {
    _old = FlutterError.onError;
    FlutterError.onError = (details) {
      final lines = _overflowLines(
        '${details.exceptionAsString()}\n${details.toString()}',
      );
      if (lines.isNotEmpty) {
        found.addAll(lines);
      } else {
        _old?.call(details);
      }
    };
  }

  void stop() {
    FlutterError.onError = _old;
  }

  void drain() {
    for (var i = 0; i < 10; i++) {
      final Object? e = tester.takeException();
      if (e == null) break;
      found.addAll(_overflowLines(e.toString()));
    }
  }
}

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

/// Cuộn qua toàn bộ nội dung (nếu màn cuộn được) rồi cuộn lại đầu.
Future<void> _scrollThrough(WidgetTester tester) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    try {
      await tester.drag(scrollables.first, const Offset(0, -500));
    } catch (_) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Nạp font BeVietnamPro thật (theo test/overflow_sweep_test.dart):
/// flutter test mặc định ép font Ahem nên mọi Row có chữ đều "tràn" giả.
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

/// Chuỗi lỗi dài kiểu DioException thật: từng gây tràn
/// 105px ở màn Auth khi hiện nguyên lên màn hình.
const _longAuthError =
    'Đăng nhập thất bại: DioException [connection error]: The connection '
    'errored: Connection refused to http://127.0.0.1:8000/v1/api/auth/login '
    'because the backend is not reachable, please check adb reverse and '
    'restart the server and try again later with the same account.';

const _viewports = [
  Size(360, 800),
  Size(392, 851),
  Size(320, 700),
];

/// Đi từ bước 1 sang bước 2 check-in bằng cách chạm địa điểm đầu tiên.
/// ensureVisible trước khi chạm: sau _scrollThrough tile đầu có thể nằm
/// dưới thanh tiêu đề (danh sách dài hơn sau khi làm giàu mock data),
/// chạm thẳng sẽ trượt và kẹt ở bước 1 — không phải lỗi app.
Future<void> _goToCheckinStep2(WidgetTester tester) async {
  final firstPlace = find.byType(ListTile).first;
  await tester.ensureVisible(firstPlace);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(firstPlace);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

/// Chờ bottom sheet trượt lên xong (entrance ~400-600ms) rồi mới bấm nút
/// trong sheet — bấm sớm thì nút còn nằm ngoài viewport, tap trượt.
Future<void> _waitForSheetButton(WidgetTester tester, String label) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    final f = find.text(label);
    if (f.evaluate().isNotEmpty &&
        tester.getCenter(f).dy < tester.view.physicalSize.height) {
      return;
    }
  }
}

/// Chờ dialog xác nhận check-in hiện (createCheckin + refresh + load
/// feed mất ~1s với mock), tối đa ~3,6s.
Future<void> _waitForCheckinDialog(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    if (find.text('Check-in thành công!').evaluate().isNotEmpty) return;
  }
}

// ---------------------------------------------------------------------------
// Check-in
// ---------------------------------------------------------------------------

void _checkinViewportTests() {
  for (final size in _viewports) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('checkin buoc 1+2 khong tran [$label]', (tester) async {
      await _setViewport(tester, size);
      final prefs = await _mockPrefs();
      final watch = _OverflowWatch(tester)..start();

      await tester.pumpWidget(_wrap('/checkin', prefs));
      await _pumpSettled(tester);
      await _scrollThrough(tester);

      // Bước 1: không hiện "+10 sao" ở đâu (10 sao là phí mở trip mới).
      expect(find.textContaining('+10 sao'), findsNothing);
      expect(find.text('Ghim bản đồ'), findsOneWidget);

      // Sang bước 2.
      await _goToCheckinStep2(tester);
      await _scrollThrough(tester);
      await _pumpSettled(tester);

      // Bước 2: mini map + quy tắc thưởng đúng + không "+10 sao".
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(
        find.text('Sao thưởng theo mức xác thực, tối đa 50 sao/ngày'),
        findsOneWidget,
      );
      expect(find.textContaining('+10 sao'), findsNothing);
      expect(find.text('Tiếp tục'), findsOneWidget);
      // Không GPS trong test -> fallback hiện rõ + cho chọn điểm tay.
      expect(
        find.textContaining('Không lấy được vị trí GPS'),
        findsOneWidget,
      );
      expect(find.text('Chọn điểm gần nhất'), findsOneWidget);

      watch.drain();
      watch.stop();
      expect(
        watch.found,
        isEmpty,
        reason: 'Tràn RenderFlex check-in [$label]: ${watch.found}',
      );
    });
  }

  testWidgets('checkin chon diem gan nhat tu fallback GPS', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/checkin', prefs));
    await _pumpSettled(tester);
    await _goToCheckinStep2(tester);
    await _pumpSettled(tester);

    // Fallback GPS -> mở sheet chọn điểm -> chọn 1 điểm -> sheet đóng.
    await tester.tap(find.text('Chọn điểm gần nhất'));
    await _waitForSheetButton(tester, 'Chọn địa điểm check-in');
    final firstOption = find.byType(ListTile).first;
    await tester.tap(firstOption);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Chọn địa điểm check-in'), findsNothing);
  });

  testWidgets('checkin tim khong thay hien empty state', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/checkin', prefs));
    await _pumpSettled(tester);

    await tester.enterText(find.byType(TextField).first, 'zzzz-khong-co');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Không tìm thấy địa điểm'), findsOneWidget);
    expect(find.byType(AppEmptyState), findsOneWidget);

    await tester.tap(find.text('Xóa tìm kiếm'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('checkin submit hien sao tu server + chong bam 2 lan',
      (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    final repo = _CountingFeedRepo();
    await tester.pumpWidget(
      _wrap(
        '/checkin',
        prefs,
        extraOverrides: [
          feedRepositoryProvider.overrideWithValue(repo),
        ],
      ),
    );
    await _pumpSettled(tester);
    await _goToCheckinStep2(tester);
    await _pumpSettled(tester);

    // Bấm "Tiếp tục" 2 lần liên tiếp trong lúc đang gửi.
    await tester.tap(find.text('Tiếp tục'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Đang gửi...'), findsOneWidget);
    await tester.tap(
      find.text('Đang gửi...'),
      warnIfMissed: false,
    );
    await _waitForCheckinDialog(tester);
    expect(repo.createCheckinCalls, 1);

    // Xác nhận thành công + số sao TỪ SERVER (repo trả 1), không "+10".
    expect(find.text('Check-in thành công!'), findsOneWidget);
    expect(find.text('Bạn nhận được +1 sao.'), findsOneWidget);
    expect(find.textContaining('+10 sao'), findsNothing);

    // Đóng xác nhận -> về lại màn check-in (pop trong harness 1 route).
    await tester.tap(find.text('Xong'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Check-in thành công!'), findsNothing);
    // Xả timer còn chờ (feed load tự chạy lần 2 qua build() + delay
    // skeleton 600ms) để test kết thúc sạch.
    await tester.pump(const Duration(seconds: 3));
  });
}

// ---------------------------------------------------------------------------
// Auth / onboarding
// ---------------------------------------------------------------------------

void _onboardingViewportTests() {
  for (final size in _viewports) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('onboarding 4 slide khong tran [$label]', (tester) async {
      await _setViewport(tester, size);
      final prefs = await _mockPrefs();
      final watch = _OverflowWatch(tester)..start();

      await tester.pumpWidget(_wrap('/onboarding', prefs));
      await _pumpSettled(tester);
      expect(find.text('Tạo bản đồ du lịch riêng'), findsOneWidget);
      expect(find.text('Bỏ qua'), findsOneWidget);

      // Lướt hết 4 slide, kiểm tra slogan gốc từng slide.
      const titles = [
        'Tạo bản đồ du lịch riêng',
        'Xem bạn bè đã đi đâu',
        'Một kế hoạch, cả nhóm cùng đi',
        'Tìm được chỗ hay? Chia sẻ ngay',
      ];
      for (var i = 1; i < titles.length; i++) {
        await tester.drag(
          find.byType(PageView),
          Offset(-size.width, 0),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text(titles[i]), findsOneWidget);
      }
      // Slide cuối: nút "Bắt đầu" thay cho "Tiếp tục".
      expect(find.text('Bắt đầu'), findsOneWidget);

      watch.drain();
      watch.stop();
      expect(
        watch.found,
        isEmpty,
        reason: 'Tràn RenderFlex onboarding [$label]: ${watch.found}',
      );
    });
  }

  testWidgets('onboarding Bo qua di thang toi dang nhap, khong dieu khoan', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/onboarding', prefs));
    await _pumpSettled(tester);
    await tester.tap(find.text('Bỏ qua'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
    expect(find.textContaining('Điều khoản'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('onboarding Bat dau o slide cuoi di thang toi dang nhap', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/onboarding', prefs));
    await _pumpSettled(tester);
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(PageView), const Offset(-360, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Bắt đầu'), findsOneWidget);
    await tester.tap(find.text('Bắt đầu'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
    expect(find.textContaining('Điều khoản'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
  });
}

void _authTests() {
  for (final size in _viewports) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('auth loi dai khong tran [$label]', (tester) async {
      await _setViewport(tester, size);
      final prefs = await _mockPrefs();
      final watch = _OverflowWatch(tester)..start();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authProvider.overrideWith(
              () => _FakeAuthNotifier(
                const AuthState(errorMessage: _longAuthError),
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: _router('/auth'),
          ),
        ),
      );
      await _pumpSettled(tester);
      await _scrollThrough(tester);
      await _pumpSettled(tester);

      // Lỗi dài vẫn hiện (cuộn + ellipsis) nhưng không tràn màn hình.
      expect(find.textContaining('DioException'), findsOneWidget);

      watch.drain();
      watch.stop();
      expect(
        watch.found,
        isEmpty,
        reason: 'Tràn RenderFlex auth [$label]: ${watch.found}',
      );
    });
  }

  testWidgets('auth dang nhap that bai hien loi ngan gon', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
          authRepositoryProvider.overrideWithValue(_ThrowingAuthRepo(
            _InMemorySecureStorage(),
          )),
          // Dùng AuthNotifier thật để chạy đúng đường rút gọn lỗi.
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: _router('/auth'),
        ),
      ),
    );
    await _pumpSettled(tester);

    // Mở sheet demo (2 TextField phải còn nguyên) rồi đăng nhập.
    await tester.tap(find.text('Đăng nhập tài khoản demo (tung)'));
    await _waitForSheetButton(tester, 'Đăng nhập');
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Tài khoản hoặc email'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Lỗi hiện trên màn Auth phải ngắn (< 80 ký tự), không raw DioException.
    final errorFinder = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.style?.color == AppColors.dangerRed &&
          (w.data ?? '').isNotEmpty,
    );
    expect(errorFinder, findsOneWidget);
    final shown = (tester.widget<Text>(errorFinder).data)!;
    expect(shown.length, lessThan(80), reason: 'Lỗi auth quá dài: $shown');
    expect(shown, isNot(contains('DioException')));
  });

  testWidgets('auth sheet demo giu nguyen 2 TextField + prefill tung',
      (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/auth', prefs));
    await _pumpSettled(tester);
    await tester.tap(find.text('Đăng nhập tài khoản demo (tung)'));
    await tester.pump(const Duration(milliseconds: 300));
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    expect(
      tester.widget<TextField>(fields.first).controller?.text,
      'tung',
    );
    expect(
      tester.widget<TextField>(fields.last).controller?.text,
      'demo1234',
    );
  });

  testWidgets('auth dang nhap Google thanh cong ve Home', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(_InMemorySecureStorage()),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: _router('/auth'),
        ),
      ),
    );
    await _pumpSettled(tester);
    await tester.tap(find.text('Tiếp tục với Google'));
    await tester.pump(const Duration(milliseconds: 300));
    // Đang đăng nhập: nút bị thay bằng spinner (không bấm 2 lần được).
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('auth Bo qua dang nhap ve Home', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/auth', prefs));
    await _pumpSettled(tester);
    await tester.tap(find.text('Bỏ qua đăng nhập'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('auth nut Apple mo sheet Apple ID roi vao tai khoan demo',
      (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(_InMemorySecureStorage()),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: _router('/auth'),
        ),
      ),
    );
    await _pumpSettled(tester);
    await tester.tap(find.text('Tiếp tục với Apple'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    // Sheet Apple ID: tên + email che một phần của tài khoản demo.
    expect(find.text('Đăng nhập bằng Apple ID'), findsOneWidget);
    expect(find.text('Công Tùng'), findsOneWidget);
    expect(find.text('c•••g@icloud.com'), findsOneWidget);
    await tester.ensureVisible(find.text('Tiếp tục'));
    await tester.pump();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Home'), findsOneWidget);
  });
}

// ---------------------------------------------------------------------------
// Quest
// ---------------------------------------------------------------------------

const _quest3 = Quest(
  id: 'q3',
  title: 'Quest ba checkpoint',
  description: 'Khám phá ba điểm nổi tiếng trong phố cổ.',
  city: 'Hà Nội',
  difficulty: 'Dễ',
  rewardStars: 30,
  checkpoints: [
    QuestCheckpoint(id: 'cp1', question: 'Câu 1?'),
    QuestCheckpoint(id: 'cp2', question: 'Câu 2?'),
    QuestCheckpoint(id: 'cp3', question: 'Câu 3?'),
  ],
);

void _questListTests() {
  for (final size in _viewports) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('quest list hien du + khong tran [$label]', (tester) async {
      await _setViewport(tester, size);
      final prefs = await _mockPrefs();
      final watch = _OverflowWatch(tester)..start();

      await tester.pumpWidget(_wrap('/quests', prefs));
      await _pumpSettled(tester);
      await _scrollThrough(tester);

      expect(find.text('Bí ẩn 36 Phố Phường'), findsOneWidget);
      expect(find.text('Dấu ấn Cố Đô Huế'), findsOneWidget);
      // Card hiện tiến độ + trạng thái, chưa chơi thì ghi rõ.
      expect(find.textContaining('Chưa chơi · 1 checkpoint'), findsNWidgets(2));
      expect(find.textContaining('Thưởng +15 sao'), findsOneWidget);
      expect(find.textContaining('Thưởng +25 sao'), findsOneWidget);

      watch.drain();
      watch.stop();
      expect(
        watch.found,
        isEmpty,
        reason: 'Tràn RenderFlex quest list [$label]: ${watch.found}',
      );
    });
  }

  testWidgets('quest list dang load hien skeleton', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      _wrap(
        '/quests',
        prefs,
        extraOverrides: [
          questProvider.overrideWith(
            () => _FakeQuestNotifier(const QuestState(isLoading: true)),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SkeletonBox), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('quest list rong hien AppEmptyState + thu lai', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      _wrap(
        '/quests',
        prefs,
        extraOverrides: [
          questProvider.overrideWith(
            () => _FakeQuestNotifier(
              const QuestState(quests: [], isLoading: false),
            ),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AppEmptyState), findsOneWidget);
    expect(find.text('Chưa có quest nào'), findsOneWidget);
    // Thử lại tải được quest mock về.
    await tester.tap(find.text('Thử lại'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bí ẩn 36 Phố Phường'), findsOneWidget);
  });

  testWidgets('quest card hien tien do 2/3 cua luot dang choi',
      (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      _wrap(
        '/quests',
        prefs,
        extraOverrides: [
          questProvider.overrideWith(
            () => _FakeQuestNotifier(
              QuestState(
                quests: const [_quest3],
                selectedQuest: _quest3,
                currentRun: const QuestRun(
                  id: 'run1',
                  questId: 'q3',
                  visited: ['cp1', 'cp2'],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Quest ba checkpoint'), findsOneWidget);
    expect(find.textContaining('Khám phá ba điểm'), findsOneWidget);
    expect(find.text('Đang chơi · 2/3 checkpoint'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('quest card hien da hoan thanh 3/3', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(
      _wrap(
        '/quests',
        prefs,
        extraOverrides: [
          questProvider.overrideWith(
            () => _FakeQuestNotifier(
              QuestState(
                quests: const [_quest3],
                selectedQuest: _quest3,
                currentRun: const QuestRun(
                  id: 'run1',
                  questId: 'q3',
                  status: 'finished',
                  visited: ['cp1', 'cp2', 'cp3'],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Đã hoàn thành · 3/3 checkpoint'), findsOneWidget);
  });
}

Future<void> _openFirstQuestPlay(WidgetTester tester) async {
  await tester.tap(find.text('Chơi').first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void _questPlayTests() {
  testWidgets('quest tra loi dung -> hoan thanh + sao', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/quests', prefs));
    await _pumpSettled(tester);
    await _openFirstQuestPlay(tester);

    expect(find.text('Checkpoint 1/1'), findsOneWidget);
    expect(find.text('Quét QR'), findsOneWidget);
    expect(
      find.text('Tháp Rùa nằm trên hồ nào ở trung tâm Hà Nội?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Hồ Hoàn Kiếm'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Trả lời'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Đã hoàn thành quest!'), findsOneWidget);
    expect(find.textContaining('+15 sao'), findsWidgets);
    // Xả timer toast "Hoàn thành quest!".
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('quest tra loi sai hien hint tu server/mock', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/quests', prefs));
    await _pumpSettled(tester);
    await _openFirstQuestPlay(tester);

    await tester.tap(find.text('Hồ Tây'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Trả lời'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    // Hint hiện cả dạng text đỏ trong màn + toast.
    expect(find.text('Chưa đúng, thử lại nhé!'), findsWidgets);
    // Vẫn ở checkpoint 1/1, chưa hoàn thành.
    expect(find.text('Checkpoint 1/1'), findsOneWidget);
    expect(find.text('Đã hoàn thành quest!'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('quest nut Quet QR mo duoc man quet', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/quests', prefs));
    await _pumpSettled(tester);
    await _openFirstQuestPlay(tester);

    await tester.tap(find.text('Quét QR'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    // AppBar màn quét + hướng dẫn hiện ra, không văng lỗi.
    expect(find.textContaining('Quét QR —'), findsOneWidget);
    expect(
      find.text('Hướng camera vào mã QR tại địa điểm checkpoint'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

void _questBuilderTests() {
  testWidgets('quest builder rong hien AppEmptyState', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/quest-builder', prefs));
    await _pumpSettled(tester);
    expect(find.byType(AppEmptyState), findsOneWidget);
    expect(find.text('Bạn chưa dựng quest nào'), findsOneWidget);
    expect(find.text('Tạo quest'), findsOneWidget);
  });

  testWidgets('quest builder validate ten + checkpoint', (tester) async {
    await _setViewport(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    await tester.pumpWidget(_wrap('/quest-builder', prefs));
    await _pumpSettled(tester);

    // Mở editor từ FAB. Lưu ý: sau tap điều hướng cần pump 2 lần
    // onTap chạy giữa frame pump đầu nên route mới chỉ build ở frame
    // sau (1 pump thì màn mới chưa kịp xuất hiện).
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tạo quest mới'), findsOneWidget);

    // Lưu khi chưa nhập tên -> báo rõ.
    await tester.tap(find.text('Lưu bản nháp'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Nhập tên quest trước đã'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Nhập tên, lưu khi chưa có checkpoint -> báo rõ.
    await tester.enterText(find.byType(TextField).first, 'Quest test');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Lưu bản nháp'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Thêm ít nhất 1 checkpoint'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Mở dialog thêm checkpoint, bấm "Thêm" khi trống -> báo rõ,
    // dialog vẫn mở (không đóng im lặng).
    await tester.tap(find.text('Thêm'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Thêm checkpoint'), findsOneWidget);
    final dialogAdd = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Thêm'),
    );
    await tester.tap(dialogAdd);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Nhập câu hỏi và đáp án trước đã'), findsOneWidget);
    expect(find.text('Thêm checkpoint'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}

void main() {
  setUpAll(_loadAppFonts);

  // Geolocator không có plugin thật trong flutter test: lời gọi
  // MethodChannel treo mãi thay vì ném lỗi -> mock kênh mặc định của
  // geolocator_platform_interface để checkPermission trả "denied" ngay
  // (fallback GPS hiện ra, màn hình không kẹt ở "Đang xác thực...").
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator'),
          (MethodCall call) async {
            switch (call.method) {
              case 'checkPermission':
                return 0; // LocationPermission.denied
              case 'isLocationServiceEnabled':
                return false;
              case 'getCurrentPosition':
                throw PlatformException(code: 'PERMISSION_DENIED');
              default:
                return null;
            }
          },
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator'),
          null,
        );
  });

  group('check-in', _checkinViewportTests);
  group('onboarding', _onboardingViewportTests);
  group('auth', _authTests);
  group('quest list', _questListTests);
  group('quest play', _questPlayTests);
  group('quest builder', _questBuilderTests);
}

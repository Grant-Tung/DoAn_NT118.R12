import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/auth/presentation/auth_screen.dart';
import 'package:travelplanner/features/budget/presentation/add_expense_screen.dart';
import 'package:travelplanner/features/budget/presentation/currency_converter_sheet.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';

/// Task 10 phần A: vá sạch "chưa hỗ trợ" — đăng nhập Apple vào tài
/// khoản demo, quét hóa đơn ra kết quả mẫu sửa được rồi lưu thành chi
/// tiêu thật, sheet quy đổi nhanh tính đúng 2 chiều.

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

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('vi'), Locale('en')],
      locale: const Locale('vi'),
      home: home,
    ),
  );
}

void main() {
  // Font thật của app để đo tràn đúng như trên máy.
  setUpAll(() async {
    final loader = FontLoader('BeVietnamPro')
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
    await loader.load();
  });

  group('quy đổi nhanh — hàm thuần', () {
    test('ngoại tệ -> VND và VND -> ngoại tệ theo tỷ giá tham khảo', () {
      expect(convertForeignToVnd(10, 'USD'), 250000);
      expect(convertForeignToVnd(10, 'EUR'), 270000);
      expect(convertForeignToVnd(1000, 'JPY'), 170000);
      expect(convertForeignToVnd(10000, 'KRW'), 190000);
      expect(convertVndToForeign(250000, 'USD'), 10);
      expect(convertVndToForeign(270000, 'EUR'), 10);
      expect(convertVndToForeign(170000, 'JPY'), 1000);
      expect(convertVndToForeign(190000, 'KRW'), 10000);
      // Mã lạ / số âm không quy đổi bừa.
      expect(convertForeignToVnd(10, 'XXX'), 0);
      expect(convertVndToForeign(-5, 'USD'), 0);
    });
  });

  testWidgets('Apple: sheet Apple ID -> vào tài khoản demo Công Tùng',
      (tester) async {
    _setViewport(tester, const Size(360, 800));
    final prefs = await _prefs();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(_InMemorySecureStorage()),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/auth',
      routes: [
        GoRoute(path: '/auth', builder: (_, _) => const AuthScreen()),
        GoRoute(
          path: '/home',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('Home'))),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục với Apple'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Đăng nhập bằng Apple ID'), findsOneWidget);
    expect(find.text('Công Tùng'), findsOneWidget);
    expect(find.text('c•••g@icloud.com'), findsOneWidget);
    expect(find.textContaining('chưa hỗ trợ'), findsNothing);
    await tester.ensureVisible(find.text('Tiếp tục'));
    await tester.pump();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Home'), findsOneWidget);
    final user = container.read(authProvider).user;
    expect(user?.displayName, 'Công Tùng');
    expect(user?.username, 'congtung.di');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Apple sheet không tràn ở 320x700', (tester) async {
    _setViewport(tester, const Size(320, 700));
    final prefs = await _prefs();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(_InMemorySecureStorage()),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(_InMemorySecureStorage()),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const AuthScreen()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tiếp tục với Apple'));
    await tester.tap(find.text('Tiếp tục với Apple'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Đăng nhập bằng Apple ID'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'quét hóa đơn mẫu: kết quả sửa được, lưu thành chi tiêu thật',
      (tester) async {
    _setViewport(tester, const Size(360, 800));
    final prefs = await _prefs();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/add-expense'),
                child: const Text('Mở thêm chi phí'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/add-expense',
          builder: (_, _) =>
              const AddExpenseScreen(tripId: 'trip_hue_2026'),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('vi'), Locale('en')],
          locale: const Locale('vi'),
          routerConfig: router,
        ),
      ),
    );
    await tester.tap(find.text('Mở thêm chi phí'));
    await tester.pumpAndSettle();
    // Chờ trip mock load xong (Future.delayed trong repository).
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.text('Quét hóa đơn'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Quét hóa đơn'));
    await tester.pump();
    await tester.tap(find.text('Quét hóa đơn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dùng hóa đơn mẫu'));
    await tester.pump(const Duration(milliseconds: 500));
    // Chờ sheet kiểm tra trượt lên xong hẳn.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    // Sheet kiểm tra: mẫu đầu tiên là bún chả 185000, nhóm Ăn uống.
    expect(find.text('Kiểm tra hóa đơn'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('receipt_desc_field')),
          )
          .controller
          ?.text,
      'Quán Bún Chả Hương Liên',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('receipt_amount_field')),
          )
          .controller
          ?.text,
      '185000',
    );
    // Sửa cả mô tả lẫn số tiền trước khi lưu.
    await tester.enterText(
      find.byKey(const ValueKey('receipt_desc_field')),
      'Bún chả trưa nay',
    );
    await tester.enterText(
      find.byKey(const ValueKey('receipt_amount_field')),
      '200000',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Lưu chi tiêu'));
    await tester.pump();
    await tester.tap(find.text('Lưu chi tiêu'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    final trip = container
        .read(tripListProvider)
        .firstWhere((t) => t.id == 'trip_hue_2026');
    final saved = trip.expenses.where((e) => e.title == 'Bún chả trưa nay');
    expect(saved, hasLength(1));
    expect(saved.single.amountVnd, 200000);
    expect(saved.single.category, 'Ăn uống');
    // Lưu xong quay về màn trước.
    expect(find.text('Mở thêm chi phí'), findsOneWidget);
    // Xả timer toast.
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet kiểm tra hóa đơn không tràn ở 320x700',
      (tester) async {
    _setViewport(tester, const Size(320, 700));
    final prefs = await _prefs();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      _app(
        container,
        const AddExpenseScreen(tripId: 'trip_hue_2026'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.text('Quét hóa đơn'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Quét hóa đơn'));
    await tester.pump();
    await tester.tap(find.text('Quét hóa đơn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dùng hóa đơn mẫu'));
    await tester.pump(const Duration(milliseconds: 500));
    // Chờ sheet kiểm tra trượt lên xong hẳn.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Kiểm tra hóa đơn'), findsOneWidget);
    expect(find.text('Lưu chi tiêu'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Hủy'));
    await tester.pump();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
  });

  testWidgets('quy đổi nhanh tính đúng 2 chiều, không tràn 320x700',
      (tester) async {
    _setViewport(tester, const Size(320, 700));
    final prefs = await _prefs();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    int? picked;
    await tester.pumpWidget(
      _app(
        container,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  picked = await showCurrencyConverterSheet(context);
                },
                child: const Text('Mở quy đổi'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở quy đổi'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Quy đổi nhanh'), findsOneWidget);
    expect(find.textContaining('tỷ giá tham khảo'), findsWidgets);
    // Chiều 1: 10 USD -> 250000 VND.
    await tester.enterText(
      find.byKey(const ValueKey('fx_foreign_field')),
      '10',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('fx_vnd_field')))
          .controller
          ?.text,
      '250000',
    );
    // Chiều 2: sửa VND thành 270000, đổi sang EUR -> 10 EUR.
    await tester.enterText(
      find.byKey(const ValueKey('fx_vnd_field')),
      '270000',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'EUR'));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('fx_foreign_field')))
          .controller
          ?.text,
      '10',
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Dùng số tiền này'));
    await tester.pumpAndSettle();
    expect(picked, 270000);
  });
}

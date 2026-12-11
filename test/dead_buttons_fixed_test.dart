// Test cho các nút từng chỉ toast giả, đã nối hành động thật:
// - Settings "Nhập mã giới thiệu": mở sheet nhập mã thật, gọi
// profileProvider.applyReferralCode (như thẻ giới thiệu trên Profile).
// - Place detail nút chỉ đường: sao chép link Google Maps thật (lat/lng
// của địa điểm) thay vì toast "Mở chỉ đường Google Maps" mà không mở.
// - Tour card bookmark: báo rõ "Lưu tour — Sắp có" thay vì toast "Đã thêm"
// giả (chưa có wishlist tour trong app — không bịa state).
//
// Harness: font BeVietnamPro thật qua FontLoader (tránh false positive
// overflow của font Ahem), viewport 360x800, mock repo mặc định.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/explore/presentation/place_detail_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  final fontRegular = File(
    'assets/fonts/BeVietnamPro-Regular.ttf',
  ).readAsBytesSync();
  final fontBold = File(
    'assets/fonts/BeVietnamPro-Bold.ttf',
  ).readAsBytesSync();
  final fontSemiBold = File(
    'assets/fonts/BeVietnamPro-SemiBold.ttf',
  ).readAsBytesSync();
  final loader = FontLoader('BeVietnamPro')
    ..addFont(Future.value(ByteData.view(fontRegular.buffer)))
    ..addFont(Future.value(ByteData.view(fontBold.buffer)))
    ..addFont(Future.value(ByteData.view(fontSemiBold.buffer)));
  await loader.load();
}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

User _adminUser() => const User(
      id: 'u1',
      email: 'admin@demo.local',
      displayName: 'Admin Demo',
      username: 'admin_demo',
      role: 'admin',
    );

Widget _wrap(
  Widget child,
  SharedPreferences prefs,
  ProviderContainer container,
) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

/// Cuộn CustomScrollView chính cho tới khi [target] được build rồi hiện
/// hẳn ra. Không dùng `scrollUntilVisible`: màn có nhiều Scrollable lồng
/// nhau nên nó lỗi "Too many elements" (xem add_to_trip_test.dart).
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 12 && target.evaluate().isEmpty; i++) {
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -500),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('Settings: Nhap ma gioi thieu mo sheet that + ap dung ma',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _FakeAuthNotifier(AuthState(user: _adminUser())),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(const SettingsScreen(), prefs, container));
    await _pumpSettled(tester);

    await tester.tap(find.text('Nhập mã giới thiệu'));
    await _pumpSettled(tester);
    expect(find.text('Mã giới thiệu'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'TP-CONGTUNG');
    await tester.tap(find.text('Áp dụng'));
    await _pumpSettled(tester);

    // Mock applyReferralCode thành công (không throw) sau 120ms.
    expect(find.text('Đã nhập mã giới thiệu'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'Place detail: nut chi duong sao chep link Google Maps that',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Clipboard.setData trong test cần mock kênh platform, nếu không
    // lệnh gọi async sẽ lỗi MissingPlugin.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform,
            (MethodCall call) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _FakeAuthNotifier(AuthState(user: _adminUser())),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _wrap(const PlaceDetailScreen(placeId: 'p_hanoi_1'), prefs, container),
    );
    await _pumpSettled(tester);
    expect(find.text('Hoan Kiem Lake'), findsOneWidget);

    await tester.tap(
      find.widgetWithIcon(CircleIconButton, Icons.location_on_outlined),
    );
    await _pumpSettled(tester);
    expect(find.text('Đã sao chép liên kết chỉ đường'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Place detail: bookmark tour bao ro "Sap co", khong toast gia',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _FakeAuthNotifier(AuthState(user: _adminUser())),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _wrap(const PlaceDetailScreen(placeId: 'p_hanoi_1'), prefs, container),
    );
    await _pumpSettled(tester);

    await _scrollTo(tester, find.text('Tour & Hoạt động'));
    await _pumpSettled(tester);
    // Bookmark đầu tiên trong cây widget là của tour card (review nằm
    // sau tour trong layout).
    await tester.tap(find.byIcon(Icons.bookmark_border).first);
    await _pumpSettled(tester);
    expect(find.text('Lưu tour — Sắp có'), findsOneWidget);
    expect(find.text('Đã thêm'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });
}

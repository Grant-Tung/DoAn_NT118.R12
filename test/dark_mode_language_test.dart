import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/localization/locale_provider.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/chat/presentation/chat_inbox_screen.dart';
import 'package:travelplanner/features/explore/presentation/explore_screen.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/onboarding/presentation/onboarding_screen.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';

/// rà soát Dark Mode các màn chính (không tràn,
/// nền tối đúng token) và công tắc ngôn ngữ Việt/Anh ở Cài đặt.

class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    user: User(
      id: 'u_tung',
      email: 'tung@demo.local',
      displayName: 'Công Tùng',
      username: 'congtung.di',
      role: 'user',
    ),
  );
}

Widget _wrap(SharedPreferences prefs, Widget home, {bool dark = true}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(_FakeAuthNotifier.new),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  const viewports = [Size(320, 700), Size(360, 800), Size(412, 915)];
  final screens = <String, Widget Function()>{
    'Feed': () => const FeedScreen(),
    'Explore': () => const ExploreScreen(),
    'Profile': () => const ProfileScreen(),
    'Settings': () => const SettingsScreen(),
    'Chat': () => const ChatInboxScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('dark mode ${entry.key} không tràn 3 viewport', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_wrap(prefs, entry.value()));
        await _settle(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} tràn/lỗi ở $size dark',
        );
        // Nền scaffold phải là nền tối, không card trắng gắt toàn màn.
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        final bg = scaffold.backgroundColor;
        if (bg != null) {
          expect(
            bg.computeLuminance(),
            lessThan(0.2),
            reason: '${entry.key} nền sáng trong dark mode ở $size',
          );
        }
      }
    });
  }

  testWidgets('công tắc ngôn ngữ Việt -> English ở Cài đặt', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authProvider.overrideWith(_FakeAuthNotifier.new),
        ],
        // MaterialApp phải nghe localeProvider như app thật (main.dart);
        // hardcode locale ở đây thì chọn English không đổi được chữ nào.
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return MaterialApp(
              theme: AppTheme.lightTheme,
              locale: ref.watch(localeProvider) ?? const Locale('vi'),
              supportedLocales: AppStrings.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const SettingsScreen(),
            );
          },
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Tài khoản'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Ngôn ngữ'), 200);
    await tester.tap(find.text('Ngôn ngữ'));
    await _settle(tester);
    expect(find.text('English'), findsOneWidget);
    await tester.tap(find.text('English'));
    await _settle(tester);
    expect(container.read(localeProvider)?.languageCode, 'en');
    // Nhãn chính phải đổi thật sang tiếng Anh, không chỉ lưu lựa chọn.
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Cài đặt'), findsNothing);
    expect(find.text('Ngôn ngữ'), findsNothing);

    // Chọn lại tiếng Việt thì chữ quay về tiếng Việt.
    await tester.tap(find.text('Language'));
    await _settle(tester);
    await tester.tap(find.text('Tiếng Việt'));
    await _settle(tester);
    expect(container.read(localeProvider)?.languageCode, 'vi');
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Ngôn ngữ'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('nhãn chính các màn chính có bản Việt/Anh khác nhau', () {
    const keys = [
      'settings',
      'language',
      'accountSection',
      'appSection',
      'appearance',
      'logout',
      'navHome',
      'navMap',
      'navChat',
      'navProfile',
      'feed',
      'yourTrips',
      'createTrip',
      'nearbySuggestions',
      'searchPlacesHint',
      'myLocation',
      'savedTab',
      'writePost',
      'editProfileShort',
      'postsSection',
      'trips',
      'reviews',
    ];
    for (final key in keys) {
      final vi = AppStrings.translate(const Locale('vi'), key);
      final en = AppStrings.translate(const Locale('en'), key);
      expect(vi, isNot(key), reason: 'thiếu bản dịch vi: $key');
      expect(en, isNot(key), reason: 'thiếu bản dịch en: $key');
      expect(vi, isNot(en), reason: 'vi/en trùng nhau: $key');
    }
    expect(AppStrings.translate(const Locale('vi'), 'feed'), 'Bảng tin');
    expect(AppStrings.translate(const Locale('en'), 'feed'), 'Feed');
  });

  testWidgets(
    'onboarding theo ngôn ngữ: vi không trộn tiếng Anh, en ngược lại',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      Widget wrap(Locale locale) => ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const OnboardingScreen(),
        ),
      );

      await tester.pumpWidget(wrap(const Locale('vi')));
      await _settle(tester);
      // Khẩu hiệu + mô tả đều chứa 'Tự tạo' nên phải khớp nguyên văn
      // từng dòng, không dùng textContaining (trùng 2 widget).
      expect(find.text('Tự tạo\nbản đồ du lịch'), findsOneWidget);
      expect(
        find.text(
          'Tự tạo bản đồ du lịch của riêng bạn cho chuyến đi tiếp theo',
        ),
        findsOneWidget,
      );
      expect(find.text('18/34 tỉnh'), findsOneWidget);
      expect(find.text('Build your own\ntravel map'), findsNothing);
      expect(
        find.text('Build your own travel map for your next trip'),
        findsNothing,
      );
      expect(find.text('18/34 provinces'), findsNothing);
      expect(find.text('Bỏ qua'), findsOneWidget);

      await tester.pumpWidget(wrap(const Locale('en')));
      await _settle(tester);
      expect(find.text('Build your own\ntravel map'), findsOneWidget);
      expect(
        find.text('Build your own travel map for your next trip'),
        findsOneWidget,
      );
      expect(find.text('Tự tạo\nbản đồ du lịch'), findsNothing);
      expect(find.text('18/34 provinces'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('icon status bar tương phản với nền theo theme', () {
    // Nền sáng -> icon tối; nền tối -> icon sáng.
    expect(
      AppTheme
          .lightTheme
          .appBarTheme
          .systemOverlayStyle
          ?.statusBarIconBrightness,
      Brightness.dark,
    );
    expect(
      AppTheme
          .darkTheme
          .appBarTheme
          .systemOverlayStyle
          ?.statusBarIconBrightness,
      Brightness.light,
    );
  });
}

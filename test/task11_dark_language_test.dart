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
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';

/// Task 11 hạng mục 4: rà soát Dark Mode các màn chính (không tràn,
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
    testWidgets('dark mode ${entry.key} không tràn 3 viewport', (
      tester,
    ) async {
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
          expect(bg.computeLuminance(), lessThan(0.2),
              reason: '${entry.key} nền sáng trong dark mode ở $size');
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
        child: Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context);
            return MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('vi'),
              supportedLocales: AppStrings.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const SettingsScreen(),
            );
          },
        ),
      ),
    );
    await _settle(tester);

    await tester.scrollUntilVisible(find.text('Ngôn ngữ'), 200);
    await tester.tap(find.text('Ngôn ngữ'));
    await _settle(tester);
    expect(find.text('English'), findsOneWidget);
    await tester.tap(find.text('English'));
    await _settle(tester);
    expect(container.read(localeProvider)?.languageCode, 'en');
    expect(tester.takeException(), isNull);
  });
}

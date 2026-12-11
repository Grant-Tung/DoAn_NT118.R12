import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/onboarding/presentation/onboarding_screen.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fix báo cáo test 2:
/// - Mục 3: badge phải '18/34 provinces' (và 3 badge phải ở các slide còn
/// lại) không còn đè lên chip trái trên màn hẹp.
/// - Mục 5: hàng chip tab Tìm kiếm hiện đủ 6 chip (Wrap), bấm được
/// chip 'Chuyến đi'.
Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _wrap(Widget child, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  group('Mục 3 — badge phải không đè chip trái (màn hẹp 320x700)', () {
    testWidgets('slide 1: 18/34 provinces không giao Hà Giang', (tester) async {
      final prefs = await _mockPrefs();
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(const OnboardingScreen(), prefs));
      await tester.pumpAndSettle();

      final badge = tester.getRect(find.text('18/34 provinces'));
      // Badge phải nằm trong màn hình và nằm dưới khung điện thoại:
      // đáy của chip trái thấp nhất (Phú Quốc, top 258) vẫn ở trên badge.
      final phuQuoc = tester.getRect(find.text('Phú Quốc'));
      expect(badge.top, greaterThan(phuQuoc.bottom));
      expect(badge.bottom, lessThanOrEqualTo(700));
      expect(badge.right, lessThanOrEqualTo(320));
      for (final left in ['Hà Giang', 'Hội An', 'Đà Lạt', 'Phú Quốc']) {
        final leftRect = tester.getRect(find.text(left));
        expect(
          badge.overlaps(leftRect),
          isFalse,
          reason: 'badge 18/34 provinces đè lên chip trái $left',
        );
      }
    });

    testWidgets('slide 2–4: badge phải không giao chip trái', (tester) async {
      final prefs = await _mockPrefs();
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(const OnboardingScreen(), prefs));
      await tester.pumpAndSettle();

      // Slide 2: 'Friends map' vs 'Cafe' / 'Beach' / 'Hidden gem'.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      var badge = tester.getRect(find.text('Friends map'));
      for (final left in ['Cafe', 'Beach', 'Hidden gem']) {
        expect(
          badge.overlaps(tester.getRect(find.text(left))),
          isFalse,
          reason: 'badge Friends map đè lên chip trái $left',
        );
      }

      // Slide 3: "Everyone's in" vs 'Itinerary' / 'Split bills'.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      badge = tester.getRect(find.text("Everyone's in"));
      for (final left in ['Itinerary', 'Split bills', 'Save memory']) {
        expect(
          badge.overlaps(tester.getRect(find.text(left))),
          isFalse,
          reason: "badge Everyone's in đè lên chip trái $left",
        );
      }

      // Slide 4: 'Your friends' vs 'Rừng Tràm Trà Sư'.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      badge = tester.getRect(find.text('Your friends'));
      expect(
        badge.overlaps(tester.getRect(find.text('Rừng Tràm Trà Sư'))),
        isFalse,
        reason: 'badge Your friends đè lên chip Rừng Tràm Trà Sư',
      );
    });
  });

  group('Mục 5 — chip tab Tìm kiếm', () {
    testWidgets('đủ 6 chip đều thấy trong màn hình, bấm được Chuyến đi', (
      tester,
    ) async {
      final prefs = await _mockPrefs();
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(const SearchScreen(), prefs));
      await tester.pumpAndSettle();

      // Gõ từ khóa để hàng chip tab hiện (chỉ hiện khi có query).
      await tester.enterText(find.byType(TextField), 'Huế');
      await tester.pumpAndSettle();

      const labels = [
        'Tất cả',
        'Địa điểm',
        'Bài đăng',
        'Người dùng',
        'Món ăn',
        'Chuyến đi',
      ];
      for (final label in labels) {
        final chip = find.widgetWithText(AppFilterChip, label);
        expect(chip, findsOneWidget, reason: 'không thấy chip $label');
        final rect = tester.getRect(chip);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(
          rect.right,
          lessThanOrEqualTo(320),
          reason: 'chip $label bị cắt khỏi màn hình (right=${rect.right})',
        );
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(700));
      }

      // Bấm chip 'Chuyến đi' (index 5): không throw, filter chuyển sang 5.
      // Mock repo nên không gọi mạng thật.
      final tripsChip = find.widgetWithText(AppFilterChip, 'Chuyến đi');
      await tester.tap(tripsChip);
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppFilterChip>(tripsChip).selected,
        isTrue,
        reason: 'bấm chip Chuyến đi nhưng filter không chuyển sang tab 5',
      );
    });
  });
}

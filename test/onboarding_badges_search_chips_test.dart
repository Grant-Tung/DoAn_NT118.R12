import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/onboarding/presentation/onboarding_screen.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kiểm tra:
/// - onboarding giản dị (ảnh + tiêu đề + mô tả) không tràn ở
/// 320x700 qua đủ 4 slide và không còn badge/chip nổi.
/// - hàng chip tab Tìm kiếm hiện đủ 6 chip (Wrap), bấm được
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
  group('onboarding giản dị không tràn (màn hẹp 320x700)', () {
    testWidgets('qua 4 slide: không tràn, không badge/chip nổi', (
      tester,
    ) async {
      final prefs = await _mockPrefs();
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(const OnboardingScreen(), prefs));
      await tester.pumpAndSettle();

      // Locale mặc định của test là tiếng Anh.
      const titles = [
        'Plan your trip',
        'Bring friends along',
        'Find good places on the map',
        'Share and review places',
      ];
      // Badge/chip nổi của bản poster cũ và thanh trạng thái giả
      // trong khung điện thoại đều đã gỡ.
      const removed = [
        '18/34 provinces',
        '18/34 tỉnh',
        'Hà Giang',
        'Hội An',
        'Friends map',
        "Everyone's in",
        'Your friends',
        '9:41',
      ];

      for (var i = 0; i < titles.length; i++) {
        expect(
          find.text(titles[i]),
          findsOneWidget,
          reason: 'không thấy tiêu đề slide ${i + 1}',
        );
        final rect = tester.getRect(find.text(titles[i]));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        for (final label in removed) {
          expect(
            find.text(label),
            findsNothing,
            reason: 'slide ${i + 1} còn badge/chip nổi "$label"',
          );
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'slide ${i + 1} tràn ở 320x700',
        );
        if (i < titles.length - 1) {
          expect(find.text('Continue'), findsOneWidget);
          await tester.drag(find.byType(PageView), const Offset(-320, 0));
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('chip tab Tìm kiếm', () {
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

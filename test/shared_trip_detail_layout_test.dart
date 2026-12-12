import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/trip_detail/presentation/shared_trip_screen.dart';
import 'package:travelplanner/shared/widgets/app_image.dart';

/// Regression cho 3 lỗi hiển thị người dùng chụp trên điện thoại thật ở
/// màn xem lịch trình người khác (chuyến Huế 3N2D 2026):
/// 1. Nhãn vị trí "HUẾ" bị ảnh bìa che nửa trên.
/// 2. Số tiền mỗi người "822.342đ" rớt chữ "đ" xuống dòng hai.
/// 3. Mục "9 ĐIỂM ĐẾN" / nội dung cuối bị thanh bình luận nổi che.

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

Future<void> _pumpScreen(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _FakeAuthNotifier(
            const AuthState(
              user: User(
                id: 'u1',
                email: 'tung@demo.local',
                displayName: 'Công Tùng',
                username: 'congtung.di',
                role: 'user',
              ),
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('vi'),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const SharedTripDetailScreen(tripId: 'trip_hue_2026'),
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

void main() {
  testWidgets('360x800: nhãn HUẾ trọn dưới ảnh bìa, tiền 1 dòng, '
      'mục điểm đến không bị thanh bình luận che', (tester) async {
    await _pumpScreen(tester, const Size(360, 800));
    expect(tester.takeException(), isNull);

    // Ảnh bìa expandedHeight 280: nhãn vị trí phải nằm trọn dưới mép
    // ảnh (trước đây đệm trên thẻ 16 < chồng lấn 20 nên bị cắt).
    final label = find.text('HUẾ');
    expect(label, findsOneWidget);
    expect(tester.getTopLeft(label).dy, greaterThanOrEqualTo(280));

    // Số tiền mỗi người hiện đủ và chỉ 1 dòng.
    final money = find.textContaining('822.342');
    expect(money, findsOneWidget);
    expect(tester.getSize(money).height, lessThan(28));

    // Cuộn lên một đoạn: tiêu đề mục điểm đến nằm trọn trên thanh
    // bình luận nổi ở đáy.
    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, -250),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    final header = find.text('9 ĐIỂM ĐẾN');
    expect(header, findsOneWidget);
    final barTop = tester.getTopLeft(find.byType(TextField)).dy;
    expect(tester.getBottomLeft(header).dy, lessThanOrEqualTo(barTop));
  });

  testWidgets('320x700: thẻ thống kê không tràn, tiền vẫn 1 dòng',
      (tester) async {
    await _pumpScreen(tester, const Size(320, 700));
    expect(tester.takeException(), isNull);

    for (final label in ['NGÀY', 'ĐIỂM', 'NGƯỜI', 'MỖI NGƯỜI']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(tester.getTopLeft(find.text('HUẾ')).dy,
        greaterThanOrEqualTo(280));
    final money = find.textContaining('822.342');
    expect(money, findsOneWidget);
    expect(tester.getSize(money).height, lessThan(28));
  });

  testWidgets('cuộn hết cỡ: nội dung cuối nằm trên thanh bình luận',
      (tester) async {
    await _pumpScreen(tester, const Size(360, 800));
    expect(tester.takeException(), isNull);

    final scrollable = find.byType(Scrollable).first;
    for (var i = 0; i < 12; i++) {
      await tester.drag(scrollable, const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    final state = tester.state<ScrollableState>(scrollable);
    expect(
      state.position.pixels,
      closeTo(state.position.maxScrollExtent, 1),
    );
    // Ảnh polaroid cuối cùng không bị thanh bình luận che (lọc theo
    // chiều rộng để loại avatar nhỏ trong chính thanh bình luận).
    final barTop = tester.getTopLeft(find.byType(TextField)).dy;
    final photoBottoms = find
        .byType(AppImage)
        .evaluate()
        .map((e) => tester.getRect(find.byWidget(e.widget)))
        .where((r) => r.width > 100)
        .map((r) => r.bottom);
    expect(photoBottoms.reduce((a, b) => a > b ? a : b),
        lessThanOrEqualTo(barTop));
  });
}

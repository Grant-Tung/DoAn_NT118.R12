import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/budget/presentation/add_expense_screen.dart';
import 'package:travelplanner/features/onboarding/presentation/onboarding_screen.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

void main() {
  testWidgets('Onboarding: poster full-screen, chữ tiếng Việt khi locale vi',
      (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(_wrap(const OnboardingScreen(), prefs));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tự tạo'), findsOneWidget);
    expect(find.textContaining('Build your own'), findsNothing);
    expect(find.text('Bỏ qua'), findsOneWidget);
    expect(find.text('Tiếp tục'), findsOneWidget);
    expect(find.text('Tạo bản đồ du lịch riêng'), findsOneWidget);
    // Tem tỉnh + chip nổi quanh khung iPhone.
    expect(find.text('Hà Giang'), findsOneWidget);
    expect(find.text('18/34 tỉnh'), findsOneWidget);
    expect(find.text('18/34 provinces'), findsNothing);
  });

  testWidgets('Trip detail: chế độ Câu chuyện dùng thẻ Polaroid',
      (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(
      _wrap(const TripDetailScreen(tripId: 'trip_hue_2026'), prefs),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    // Vẫn đủ 4 tab + toggle Câu chuyện / Lịch trình gọn.
    expect(find.text('Câu chuyện'), findsOneWidget);
    expect(find.text('Lịch trình gọn'), findsOneWidget);
    // Thẻ Polaroid ngày 1: tiêu đề + giờ trong huy hiệu tròn + giá.
    expect(find.text('Cảng hàng không Quốc tế Phú Bài'), findsOneWidget);
    expect(find.text('05:30'), findsOneWidget);
    expect(find.text('Cung An Định'), findsOneWidget);
  });

  testWidgets(
      'AddExpense: nút tiền tệ, chip chia tiền, 2 nút đáy cạnh nhau',
      (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(
      _wrap(const AddExpenseScreen(tripId: 'trip_hue_2026'), prefs),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('₫ VND'), findsOneWidget);
    expect(find.text('Chia với *'), findsOneWidget);
    expect(find.text('+ Thêm người'), findsOneWidget);
    expect(find.text('Bạn'), findsOneWidget);

    // Nút ₫ VND mở sheet "Quy đổi nhanh" (tỷ giá tham khảo): nhập
    // 10 USD ra 250000 VND rồi điền vào ô số tiền, form vẫn là VND.
    await tester.tap(find.textContaining('₫ VND'));
    await tester.pumpAndSettle();
    expect(find.text('Quy đổi nhanh'), findsOneWidget);
    expect(find.textContaining('tỷ giá tham khảo'), findsWidgets);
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
    await tester.tap(find.text('Dùng số tiền này'));
    await tester.pumpAndSettle();
    expect(find.textContaining('₫ VND'), findsOneWidget);

    // 2 nút đáy nằm dưới fold của viewport test nên phải cuộn xuống.
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Quét hóa đơn'), findsOneWidget);
    expect(find.text('Thêm chi tiêu'), findsOneWidget);
    expect(find.textContaining('Còn thiếu:'), findsOneWidget);
    expect(find.text('Chuyến đi *'), findsNothing);
  });

  testWidgets('Search: có tab Chuyến đi, tìm local theo tên trip',
      (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(_wrap(const SearchScreen(), prefs));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hue');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('Chuyến đi'), findsWidgets);
    expect(find.widgetWithText(AppFilterChip, 'Tất cả'), findsOneWidget);

    // Tab "Chuyến đi" riêng hiện trip local khớp không dấu, không nhóm khác.
    await tester.tap(find.widgetWithText(AppFilterChip, 'Chuyến đi'));
    await tester.pumpAndSettle();
    expect(find.text('Huế 3N2D 2026'), findsOneWidget);
  });
}

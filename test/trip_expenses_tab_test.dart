import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_expenses_tab.dart';

/// Chuyến Huế mẫu: tổng 9.868.104đ, 12 người, 822.342đ/người.
Trip _hueTrip({int budgetLimitVnd = 12000000}) {
  const names = [
    'Kim',
    'Minh Anh',
    'Linh',
    'Tuấn Anh',
    'Thu Hằng',
    'Đức Huy',
    'Phương Thảo',
    'Quốc Bảo',
    'Ngọc Mai',
    'Văn Nam',
    'Khánh Vy',
    'Hoàng Long',
  ];
  TripExpense expense(
    String id,
    String title,
    String category,
    int amount,
    String paidBy,
  ) => TripExpense(
    id: id,
    title: title,
    category: category,
    amountVnd: amount,
    paidBy: paidBy,
    dateLabel: '13/11/2026',
    splitWith: names,
  );
  return Trip(
    id: 'trip_hue_2026',
    title: 'Huế 3N2D 2026',
    dateRangeLabel: '13.11 → 15.11.2026',
    destinations: const ['Huế'],
    dayCount: 3,
    budgetLimitVnd: budgetLimitVnd,
    inviteCode: 'HUE2026',
    activities: const [],
    expenses: [
      expense('e1', 'Ăn uống đặc sản Huế', 'Ăn uống', 2680000, 'Kim'),
      expense('e2', 'Thuê xe di chuyển', 'Di chuyển', 158000, 'Minh Anh'),
      expense('e3', 'Vé tham quan di tích', 'Hoạt động', 2900000, 'Kim'),
      expense('e4', 'Chi phí phát sinh & quà', 'Khác', 4130104, 'Linh'),
    ],
    members: [
      const TripMember(id: 'm1', name: 'Kim (Chủ trip)', role: 'owner'),
      for (var i = 1; i < names.length; i++)
        TripMember(id: 'm${i + 1}', name: names[i], role: 'editor'),
    ],
    notes: const [],
    memoryLabels: const [],
  );
}

Widget _wrap(Trip trip, {ThemeData? theme}) => MaterialApp(
  locale: const Locale('vi'),
  supportedLocales: AppStrings.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: theme ?? AppTheme.lightTheme,
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.only(top: 16, bottom: 110),
      child: TripExpensesTab(
        trip: trip,
        onAddExpense: () {},
        onOpenSettlement: () {},
      ),
    ),
  ),
);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Nạp font thật của app: không nạp thì TextPainter/render dùng font
/// fallback của test (rộng hơn hẳn BeVietnamPro) và nhãn nhóm chi bị
/// đo oan là ellipsis ở 320px.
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

void main() {
  setUpAll(_loadAppFonts);

  test('tính nhóm chi, cân đối và quyết toán khớp số seed Huế', () {
    final trip = _hueTrip();
    expect(trip.totalExpenseVnd, 9868104);
    expect(trip.perPersonVnd, 822342);

    final categories = expenseCategoryTotals(trip);
    expect(categories.first.key, 'Khác');
    expect(categories.first.value, 4130104);
    expect(categories.map((e) => e.value).fold(0, (a, b) => a + b), 9868104);

    final balances = memberBalances(trip);
    expect(balances, hasLength(12));
    final kim = balances.firstWhere((b) => b.name.startsWith('Kim'));
    expect(kim.paidVnd, 5580000);
    expect(kim.shareVnd, 822342);
    expect(kim.netVnd, 4757658);
    expect(balances.fold(0, (s, b) => s + b.netVnd), 0);

    final debts = simplifiedDebts(balances);
    expect(debts.fold(0, (s, d) => s + d.amountVnd), 4757658 + 3307762);
    expect(debts.every((d) => d.amountVnd > 0), isTrue);
  });

  for (final size in [const Size(360, 800), const Size(320, 700)]) {
    testWidgets('tab Chi tiêu hiện thanh nhóm chi, công nợ ở $size', (
      tester,
    ) async {
      _setSize(tester, size);
      await tester.pumpWidget(_wrap(_hueTrip()));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Đã chi'), findsOneWidget);
      expect(
        find.textContaining('9.868.104 VND', findRichText: true),
        findsWidgets,
      );
      expect(
        find.textContaining('12.000.000 VND', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('822.342 VND/người'), findsOneWidget);
      expect(find.byKey(const ValueKey('expense_category_bars')),
          findsOneWidget);
      // Mỗi nhóm có thanh tỉ lệ riêng (cộng thanh ngân sách ở trên).
      expect(find.byType(LinearProgressIndicator), findsWidgets);
      for (final label in ['Khác', 'Ăn uống', 'Hoạt động', 'Di chuyển']) {
        expect(find.text(label), findsWidgets);
      }
      // Nhãn nhóm chi không bị cắt ("Hoạt đ..."/"Di chuy..."):
      // bề rộng nhãn render phải đủ cho trọn chữ ở cỡ 13.5 w600.
      for (final label in ['Hoạt động', 'Di chuyển']) {
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontFamily: 'BeVietnamPro',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(
          tester.getRect(find.text(label).first).width,
          greaterThanOrEqualTo(painter.width - 1),
          reason: 'Nhãn nhóm chi "$label" phải hiện trọn, không ellipsis',
        );
      }
      expect(find.textContaining('4.130.104 VND'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Công nợ nhóm'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ai trả ai'), findsOneWidget);
      expect(find.text('Kim (Chủ trip)'), findsOneWidget);
      // Dòng Đã trả trọn một dòng, VND không lẻ xuống dòng dưới.
      final paidLine = find.textContaining('Đã trả 5.580.000 VND');
      expect(paidLine, findsOneWidget);
      expect(
        tester.getRect(paidLine).height,
        lessThanOrEqualTo(20),
        reason: 'Dòng Đã trả phải nằm trên một dòng',
      );
      expect(find.textContaining('Phần chia 822.342 VND'), findsWidgets);
      expect(find.text('Được nhận'), findsWidgets);
      expect(find.text('Còn nợ'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('vượt ngân sách hiện thanh đỏ và dòng Vượt', (tester) async {
    _setSize(tester, const Size(360, 800));
    await tester.pumpWidget(_wrap(_hueTrip(budgetLimitVnd: 9000000)));
    await tester.pumpAndSettle();
    expect(find.text('Vượt 868.104 VND'), findsOneWidget);
    // Thanh đầu tiên là thanh ngân sách; các thanh sau là nhóm chi.
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator).first,
    );
    expect(bar.value, 1.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ai trả ai mở sheet quyết toán tối giản', (tester) async {
    _setSize(tester, const Size(360, 800));
    await tester.pumpWidget(_wrap(_hueTrip()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('who_pays_whom_button')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('who_pays_whom_button')));
    await tester.pumpAndSettle();
    expect(find.text('Quyết toán đầy đủ'), findsOneWidget);
    expect(find.textContaining('→ Kim'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark mode 320x700 không tràn', (tester) async {
    _setSize(tester, const Size(320, 700));
    await tester.pumpWidget(_wrap(_hueTrip(), theme: AppTheme.darkTheme));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('expense_category_bars')),
        findsOneWidget);
  });
}

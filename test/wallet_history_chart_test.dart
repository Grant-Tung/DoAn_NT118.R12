import 'dart:convert';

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
import 'package:travelplanner/features/booking/data/booking_models.dart';
import 'package:travelplanner/features/budget/presentation/wallet_screen.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';

/// Ví có lịch sử giao dịch đầy đủ (mẫu + đơn đặt
/// thật tp_v1_bookings + chi tiêu chuyến local) và biểu đồ thanh ngang
/// phân bổ chi tiêu 6 nhóm khớp tổng chuyến Huế 9.868.104đ.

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

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({
    'tp_v1_bookings': jsonEncode([
      BookingRecord(
        id: 'usr_test1',
        code: 'TP-HTL-TEST01',
        kind: BookingKind.hotel,
        itemId: 'hotel_test',
        title: 'Khách sạn Riverside Đà Nẵng',
        city: 'Đà Nẵng',
        image: '',
        date: DateTime(2026, 12, 20),
        quantity: 1,
        unitPriceVnd: 1850000,
        totalVnd: 1850000,
        status: 'Đã xác nhận',
        createdAt: DateTime(2026, 12, 11),
        partnerName: '',
        note: '',
        lines: const [],
      ).toJson(),
    ]),
  });
  return SharedPreferences.getInstance();
}

Widget _wrap(SharedPreferences prefs, Brightness brightness) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(_FakeAuthNotifier.new),
    ],
    child: MaterialApp(
      theme: brightness == Brightness.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const WalletScreen(),
    ),
  );
}

Future<void> _pumpLoaded(WidgetTester tester) async {
  // Chuyến seed (160ms) + quyết toán mock + đơn đặt local.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  group('walletExpenseBreakdown', () {
    test('gộp 6 nhóm, Hoạt động vào Vé & hoạt động, tổng khớp Huế', () {
      final breakdown = walletExpenseBreakdown(const [
        TripExpense(
          id: 'e1',
          title: 'Ăn uống đặc sản Huế',
          category: 'Ăn uống',
          amountVnd: 2680000,
          paidBy: 'Kim',
          dateLabel: '13/11/2026',
          splitWith: ['Kim'],
        ),
        TripExpense(
          id: 'e2',
          title: 'Thuê xe di chuyển',
          category: 'Di chuyển',
          amountVnd: 158000,
          paidBy: 'Minh Anh',
          dateLabel: '13/11/2026',
          splitWith: ['Kim'],
        ),
        TripExpense(
          id: 'e3',
          title: 'Vé tham quan di tích',
          category: 'Hoạt động',
          amountVnd: 2900000,
          paidBy: 'Kim',
          dateLabel: '14/11/2026',
          splitWith: ['Kim'],
        ),
        TripExpense(
          id: 'e4',
          title: 'Chi phí phát sinh & quà',
          category: 'Khác',
          amountVnd: 4130104,
          paidBy: 'Linh',
          dateLabel: '15/11/2026',
          splitWith: ['Kim'],
        ),
      ]);
      expect(breakdown.map((g) => g.label), [
        'Ăn uống',
        'Di chuyển',
        'Lưu trú',
        'Vé & hoạt động',
        'Mua sắm',
        'Khác',
      ]);
      expect(
        breakdown.fold<int>(0, (s, g) => s + g.amountVnd),
        9868104,
      );
      expect(
        kWalletSampleBreakdown.fold<int>(0, (s, g) => s + g.amountVnd),
        9868104,
      );
    });
  });

  group('buildWalletTransactions', () {
    test('gộp mẫu + đơn đặt + chi tiêu chuyến, mới nhất trước', () {
      final txns = buildWalletTransactions(
        bookings: [
          BookingRecord(
            id: 'usr_1',
            code: 'TP-TUR-ABC123',
            kind: BookingKind.tour,
            itemId: 'tour_1',
            title: 'Tour thuyền rồng sông Hương',
            city: 'Huế',
            image: '',
            date: DateTime(2026, 12, 20),
            quantity: 2,
            unitPriceVnd: 350000,
            totalVnd: 700000,
            status: 'Đã xác nhận',
            createdAt: DateTime(2026, 12, 11),
            partnerName: '',
            note: '',
            lines: const [],
          ),
        ],
        trips: const [],
      );
      expect(txns.first.title, 'Tour thuyền rồng sông Hương');
      expect(txns.first.amountLabel, '−700.000đ');
      expect(txns.first.isCredit, isFalse);
      // Mẫu còn hoàn tiền (+); không còn nạp sao/đặt phòng/AI credits.
      expect(txns.any((t) => t.amountLabel == '+200 ★'), isFalse);
      expect(txns.any((t) => t.title.contains('Đặt phòng')), isFalse);
      expect(txns.any((t) => t.title.contains('AI Credits')), isFalse);
      expect(txns.any((t) => t.title.contains('Hoàn tiền')), isTrue);
      for (var i = 1; i < txns.length; i++) {
        expect(
          txns[i - 1].date.isBefore(txns[i].date),
          isFalse,
          reason: 'thứ tự giảm dần theo ngày',
        );
      }
    });
  });

  for (final size in const [Size(320, 700), Size(360, 800), Size(412, 915)]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Wallet lịch sử + biểu đồ ${size.width.toInt()}x'
        '${size.height.toInt()} ${brightness.name} không tràn',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final prefs = await _mockPrefs();
          await tester.pumpWidget(_wrap(prefs, brightness));
          await _pumpLoaded(tester);
          expect(tester.takeException(), isNull);

          // Biểu đồ: tiêu đề, tổng Huế, đủ 6 nhóm + % + số tiền.
          await tester.scrollUntilVisible(
            find.text('Phân bổ chi tiêu chuyến'),
            300,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.textContaining('Tổng 9.868.104đ'), findsOneWidget);
          for (final label in [
            'Ăn uống',
            'Di chuyển',
            'Lưu trú',
            'Vé & hoạt động',
            'Mua sắm',
            'Khác',
          ]) {
            expect(find.text(label), findsWidgets, reason: label);
          }
          expect(find.text('2.680.000đ'), findsWidgets);
          expect(find.text('27,2%'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Lịch sử: đơn đặt thật đứng đầu, có nạp sao/hoàn tiền mẫu.
          await tester.scrollUntilVisible(
            find.text('Lịch sử giao dịch'),
            300,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(
            find.text('Khách sạn Riverside Đà Nẵng'),
            findsOneWidget,
          );
          expect(find.text('−1.850.000đ'), findsOneWidget);
          expect(find.text('Hoàn tiền vé Bà Nà Hills'), findsOneWidget);
          expect(find.text('+450.000đ'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Cuộn hết màn (quyết toán, nhắc nợ, PRO) vẫn không tràn.
          await tester.scrollUntilVisible(
            find.textContaining('TravelPlanner PRO'),
            400,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          expect(find.textContaining('TravelPlanner PRO'), findsWidgets);
        },
      );
    }
  }
}

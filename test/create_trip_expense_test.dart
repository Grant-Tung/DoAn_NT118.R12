import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/budget/presentation/add_expense_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/create_trip_screen.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tạo lịch trình 4 bước + Thêm chi tiêu.
///
/// - Pump 2 màn ở 3 viewport 360x800 / 392x851 / 320x700, assert không
/// overflow (font BeVietnamPro thật, như overflow_sweep_test.dart).
/// - Assert validate: chưa chọn điểm đến thì không qua bước 1; ngày quá khứ
/// không chọn được; chưa có ngân sách thì không qua bước 3; số tiền 0 /
/// thiếu mô tả / chưa chọn nhóm thì không lưu được.
/// - Assert luồng tạo trip thật qua mock repository + điều hướng tới chi
/// tiết trip mới; thumbnail ảnh hóa đơn + xóa ảnh.

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

User _demoUser() => const User(
      id: 'u1',
      email: 'tung@demo.local',
      displayName: 'Bạn',
      username: 'tung',
    );

Widget _wrap(Widget child, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(AuthState(user: _demoUser())),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      locale: const Locale('vi'),
      home: child,
    ),
  );
}

/// ImagePicker giả: trả về 1 file PNG 1x1 thật để Image.file decode được.
class _FakeImagePicker extends ImagePickerPlatform {
  _FakeImagePicker(this.file);
  final XFile file;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async =>
      file;
}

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

final _overflowRe =
    RegExp(r'A RenderFlex overflowed by (\d+) pixels on the (right|bottom)');

List<String> _overflowLines(String text) {
  final flat = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ');
  return _overflowRe
      .allMatches(flat)
      .map((m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
          'on the ${m.group(2)}.')
      .toList();
}

/// Thu lỗi overflow trong lúc pump/cuộn; trả về danh sách lỗi tìm được.
class _OverflowGuard {
  final List<String> found = [];
  FlutterExceptionHandler? _old;

  void start() {
    _old = FlutterError.onError;
    FlutterError.onError = (details) {
      final lines = _overflowLines(
        '${details.exceptionAsString()}\n${details.toString()}',
      );
      if (lines.isNotEmpty) {
        found.addAll(lines);
      } else {
        _old?.call(details);
      }
    };
  }

  void stopAndDrain(WidgetTester tester) {
    FlutterError.onError = _old;
    for (var i = 0; i < 10; i++) {
      final Object? e = tester.takeException();
      if (e == null) break;
      found.addAll(_overflowLines(e.toString()));
    }
  }
}

Future<void> _scrollThrough(WidgetTester tester) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    try {
      await tester.drag(scrollables.first, const Offset(0, -500));
    } catch (_) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}


/// Cuộn (ListView/SingleChildScrollView) tới khi [finder] hiện ra.
/// Cần thiết vì ListView/GridView chỉ build widget trong tầm nhìn.
/// scrollUntilVisible mặc định tìm Scrollable bằng.single nên lỗi
/// "Too many elements" khi màn có nhiều Scrollable lồng nhau (lịch
/// GridView trong SingleChildScrollView) — phải chỉ rõ scrollable ngoài.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}


/// pumpAndSettle trả về trước khi Future.delayed(160ms) của
/// MockTripRepository.getTrips chạy xong nên trip list vẫn rỗng;
/// pump thêm 500ms để trip load xong rồi mới assert dropdown.
Future<void> _loadTrips(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
}

/// Xả timer tự tắt của toast (showTopAppToast hẹn 2s): nếu không xả,
/// postTest của flutter_test fail với "!timersPending".
Future<void> _flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
}

ElevatedButton _nextButton(WidgetTester tester, String label) =>
    tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label));

FilledButton _saveButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Thêm chi tiêu'));


/// Ngày dùng cho test, tính động theo DateTime.now() của máy chạy test
/// (VM chạy UTC nên "hôm nay" có thể lệch 1 ngày so với giờ VN +07):
/// [past] là ngày đã qua, [start]/[end] là 2 ngày tương lai trong tháng.
({int past, int start, int end}) _testDays() {
  final now = DateTime.now();
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  final past = now.day > 1 ? now.day - 1 : -1;
  var start = now.day + 5;
  if (start > daysInMonth - 2) start = daysInMonth - 2;
  return (past: past, start: start, end: start + 2);
}

/// Đi hết 4 bước tạo trip: Hà Nội → ngày tương lai → 5.000.000 VND → Xem lại.
Future<void> _walkToReview(WidgetTester tester) async {
  final days = _testDays();
  await tester.tap(find.text('Hà Nội'));
  await tester.pump();
  await tester.tap(find.text('Tiếp tục'));
  await tester.pump();
  // GridView lịch chỉ build ô ngày trong tầm nhìn: cuộn tới ô cần bấm.
  await tester.ensureVisible(find.text('${days.start}'));
  await tester.pump();
  await tester.tap(find.text('${days.start}'));
  await tester.pump();
  await tester.ensureVisible(find.text('${days.end}'));
  await tester.pump();
  await tester.tap(find.text('${days.end}'));
  await tester.pump();
  await tester.tap(find.text('Tiếp tục'));
  await tester.pump();
  await _scrollTo(tester, find.text('5.000.000 VND'));
  await tester.tap(find.text('5.000.000 VND'));
  await tester.pump();
  await tester.tap(find.text('Tiếp tục'));
  await tester.pump();
}

void main() {
  setUpAll(_loadAppFonts);

  group('Tạo lịch trình 4 bước: validate', () {
    testWidgets('bước 1: chưa chọn điểm đến thì không qua được', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const CreateTripScreen(), prefs));
      await tester.pumpAndSettle();
      expect(find.text('Bước 1 trên 4'), findsOneWidget);
      expect(_nextButton(tester, 'Tiếp tục').onPressed, isNull);
      expect(
        find.text('Chọn ít nhất 1 điểm đến để tiếp tục'),
        findsOneWidget,
      );
      await tester.tap(find.text('Hà Nội'));
      await tester.pump();
      expect(_nextButton(tester, 'Tiếp tục').onPressed, isNotNull);
    });

    testWidgets('bước 2: ngày quá khứ không chọn được, ngày tương lai được',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const CreateTripScreen(), prefs));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hà Nội'));
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      expect(find.text('Bước 2 trên 4'), findsOneWidget);
      expect(_nextButton(tester, 'Tiếp tục').onPressed, isNull);
      final days = _testDays();
      if (days.past > 0) {
        // Bấm ngày đã qua: vẫn không qua được + hiện toast lý do.
        await tester.ensureVisible(find.text('${days.past}'));
        await tester.pump();
        await tester.tap(find.text('${days.past}'));
        await tester.pump();
        expect(_nextButton(tester, 'Tiếp tục').onPressed, isNull);
        expect(find.text('Không chọn ngày đã qua'), findsOneWidget);
      }
      await tester.ensureVisible(find.text('${days.start}'));
      await tester.pump();
      await tester.tap(find.text('${days.start}'));
      await tester.pump();
      expect(_nextButton(tester, 'Tiếp tục').onPressed, isNotNull);
      await tester.ensureVisible(find.text('${days.end}'));
      await tester.pump();
      await tester.tap(find.text('${days.end}'));
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      expect(find.text('Bước 3 trên 4'), findsOneWidget);
      await _flushToast(tester);
    });

    testWidgets('bước 3: chưa có ngân sách thì không qua được', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const CreateTripScreen(), prefs));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hà Nội'));
      await tester.pump();
      final days = _testDays();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      await tester.ensureVisible(find.text('${days.start}'));
      await tester.pump();
      await tester.tap(find.text('${days.start}'));
      await tester.pump();
      await tester.ensureVisible(find.text('${days.end}'));
      await tester.pump();
      await tester.tap(find.text('${days.end}'));
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      expect(find.text('Bước 3 trên 4'), findsOneWidget);
      expect(_nextButton(tester, 'Tiếp tục').onPressed, isNull);
      expect(
        find.text('Nhập ngân sách hoặc chọn một mức nhanh bên dưới'),
        findsOneWidget,
      );
      // Tiền tệ VND bấm được: chọn USD mở sheet Quy đổi nhanh.
      await _scrollTo(tester, find.text('₫ VND - Việt Nam Đồng'));
      await tester.tap(find.text('₫ VND - Việt Nam Đồng'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn tiền tệ'), findsOneWidget);
      expect(find.text('USD · Đô la Mỹ'), findsOneWidget);
      await tester.tap(find.text('USD · Đô la Mỹ'));
      await tester.pumpAndSettle();
      expect(find.text('Quy đổi nhanh'), findsOneWidget);
      // Đóng sheet quy đổi, quay lại form ngân sách VND.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Quy đổi nhanh'), findsNothing);
      await _scrollTo(tester, find.text('5.000.000 VND'));
      await tester.tap(find.text('5.000.000 VND'));
      await tester.pump();
      expect(_nextButton(tester, 'Tiếp tục').onPressed, isNotNull);
      await _flushToast(tester);
    });

    testWidgets('bước 4: xem lại đủ thông tin + tạo trip thật rồi điều hướng',
        (tester) async {
      final prefs = await _mockPrefs();
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const CreateTripScreen(),
          ),
          GoRoute(
            path: '/trips/:id',
            builder: (context, state) =>
                Scaffold(body: Text('Chi tiết trip ${state.pathParameters['id']}')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authProvider.overrideWith(
              () => _FakeAuthNotifier(AuthState(user: _demoUser())),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('vi'), Locale('en')],
            locale: const Locale('vi'),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _walkToReview(tester);
      expect(find.text('Xem lại'), findsOneWidget);
      expect(find.text('Bước 4 trên 4'), findsOneWidget);
      expect(find.text('1. Hà Nội'), findsOneWidget);
      expect(find.text('3 ngày'), findsOneWidget);
      expect(find.text('5.000.000 VND'), findsWidgets);
      expect(find.text('Tổng ước tính'), findsOneWidget);
      expect(find.text('1 người'), findsOneWidget);
      await tester.tap(find.text('Tạo chuyến đi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chi tiết trip usr_'), findsOneWidget);
      // Xả timer 2s của toast "Đã tạo chuyến đi" (postTest fail nếu còn).
      await _flushToast(tester);
    });
  });

  group('Thêm chi tiêu: validate', () {
    testWidgets('số tiền 0 / thiếu mô tả / chưa chọn nhóm thì không lưu được',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      final missingFinder = find.text('Còn thiếu: Số tiền, Mô tả, Nhóm chi phí');
      await _scrollTo(tester, missingFinder);
      expect(missingFinder, findsOneWidget);
      await _scrollTo(
        tester,
        find.widgetWithText(FilledButton, 'Thêm chi tiêu'),
      );
      expect(_saveButton(tester).onPressed, isNull);
      // Nhập số tiền 0 vẫn không lưu được.
      await tester.enterText(find.byType(TextField).first, '0');
      await tester.pump();
      await _scrollTo(tester, missingFinder);
      expect(missingFinder, findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
      // Nhập số tiền + mô tả nhưng chưa chọn nhóm: vẫn thiếu nhóm.
      await tester.enterText(find.byType(TextField).first, '50000');
      await tester.enterText(find.byType(TextField).at(1), 'Bún chả');
      await tester.pump();
      await _scrollTo(tester, find.text('Còn thiếu: Nhóm chi phí'));
      expect(find.text('Còn thiếu: Nhóm chi phí'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
      // Chưa chọn nhóm nào lúc mở form.
      final foodChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Ăn uống'),
      );
      expect(foodChip.selected, isFalse);
      // Tap chip NGAY (không cuộn xuống đáy rồi cuộn ngược lên trước):
      // cuộn khứ hồi làm ListView để chip ở vị trí mà hit-test của
      // tester.tap không chạm được (artifact của harness, không phải
      // lỗi app — tap chip vẫn ăn ở test 6-nhóm và test lưu).
      // Bỏ focus khỏi ô Mô tả TRƯỚC khi cuộn tới chip: toolbar chọn
      // text của EditableText (OverlayEntry Material + AnimatedOpacity +
      // Offstage) hiện DƯỚI ô đang focus khi ô sát mép trên và đè đúng
      // vị trí chip, làm tap trượt. Pump 2 lần cho fade-out xong hẳn.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await _scrollTo(tester, find.widgetWithText(ChoiceChip, 'Ăn uống'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Ăn uống'));
      await tester.pump();
      expect(find.textContaining('Còn thiếu'), findsNothing);
      expect(_saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('đủ 6 nhóm chi phí, chọn rõ trạng thái',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      for (final c in [
        'Ăn uống',
        'Di chuyển',
        'Lưu trú',
        'Hoạt động',
        'Mua sắm',
        'Khác',
      ]) {
        expect(find.widgetWithText(ChoiceChip, c), findsOneWidget);
      }
      await _scrollTo(tester, find.text('Mua sắm'));
      await tester.ensureVisible(
        find.widgetWithText(ChoiceChip, 'Mua sắm'),
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Mua sắm'));
      await tester.pump();
      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Mua sắm')).selected,
        isTrue,
      );
      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Ăn uống')).selected,
        isFalse,
      );
    });

    testWidgets('picker chuyến đi ở đầu form khi mở từ menu +, mặc định trip gần nhất',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      // Kỳ vọng tính theo ngày chạy test từ 3 trip mock cố định, theo
      // đúng luật chọn mặc định của app: đang diễn ra trước, rồi sắp tới
      // gần nhất, cuối cùng mới tới chuyến đã qua kết thúc gần nhất.
      // Nhờ vậy test còn đúng sau khi chuyến Sa Pa 09–11/01/2027 qua đi
      // (khi đó nó là chuyến đã qua gần nhất), không cứng một trip nào.
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final mockTrips =
          <({String id, String label, DateTime start, DateTime end})>[
            (
              id: 'trip_hue_2026',
              label: 'Huế 3N2D 2026 · 13.11 → 15.11.2026',
              start: DateTime(2026, 11, 13),
              end: DateTime(2026, 11, 15),
            ),
            (
              id: 'trip_danang_hoian_2026',
              label: 'Đà Nẵng – Hội An 4N3Đ · 20.12 → 23.12.2026',
              start: DateTime(2026, 12, 20),
              end: DateTime(2026, 12, 23),
            ),
            (
              id: 'trip_sapa_2026',
              label: 'Sa Pa săn mây 3N2Đ · 09.01 → 11.01.2027',
              start: DateTime(2027, 1, 9),
              end: DateTime(2027, 1, 11),
            ),
          ];
      int rankOf(({String id, String label, DateTime start, DateTime end}) t) {
        if (!today.isBefore(t.start) && !today.isAfter(t.end)) return 0;
        if (t.start.isAfter(today)) return 1;
        return 2;
      }

      int distanceOf(
        ({String id, String label, DateTime start, DateTime end}) t,
      ) => switch (rankOf(t)) {
        0 => today.difference(t.start).inDays,
        1 => t.start.difference(today).inDays,
        _ => today.difference(t.end).inDays,
      };
      mockTrips.sort((a, b) {
        final byRank = rankOf(a).compareTo(rankOf(b));
        return byRank != 0 ? byRank : distanceOf(a).compareTo(distanceOf(b));
      });
      final expected = mockTrips.first;
      final dropdown = tester.widget<DropdownButtonFormField<String>>(
        find.byType(DropdownButtonFormField<String>),
      );
      expect(dropdown.initialValue, expected.id);
      expect(find.text(expected.label), findsOneWidget);
      // Mở từ trong trip thì cố định trip đó, không có picker.
      await tester.pumpWidget(
        _wrap(const AddExpenseScreen(tripId: 'trip_hue_2026'), prefs),
      );
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    });

    testWidgets('quy đổi nhanh USD sang VND rồi điền vào ô số tiền',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      expect(find.text('₫ VND'), findsOneWidget);
      await tester.tap(find.text('₫ VND'));
      await tester.pumpAndSettle();
      expect(find.text('Quy đổi nhanh'), findsOneWidget);
      expect(find.textContaining('tỷ giá tham khảo'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('fx_foreign_field')),
        '10',
      );
      await tester.pump();
      await tester.tap(find.text('Dùng số tiền này'));
      await tester.pumpAndSettle();
      // Form chính vẫn VND, ô số tiền đã điền 10 USD quy đổi.
      expect(find.text('₫ VND'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        '250000',
      );
    });

    testWidgets('ngày chi bấm được, date picker locale vi', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      final now = DateTime.now();
      const weekdays = ['CN', 'Th 2', 'Th 3', 'Th 4', 'Th 5', 'Th 6', 'Th 7'];
      final todayLabel =
          '${weekdays[now.weekday % 7]}, ${now.day} thg ${now.month}, ${now.year}';
      await _scrollTo(tester, find.text(todayLabel));
      expect(find.text(todayLabel), findsOneWidget);
      expect(find.text('Hôm nay'), findsOneWidget);
      await tester.tap(find.text(todayLabel));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      // Chọn ngày 15 của tháng hiện tại.
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        find.text('${weekdays[DateTime(now.year, now.month, 15).weekday % 7]}, '
            '15 thg ${now.month}, ${now.year}'),
        findsOneWidget,
      );
      expect(find.text('Hôm nay'), findsNothing);
    });

    testWidgets('lưu thành công khi đủ dữ liệu', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      await tester.enterText(find.byType(TextField).first, '50000');
      await tester.enterText(find.byType(TextField).at(1), 'Bún chả');
      await _scrollTo(tester, find.text('Ăn uống'));
      await tester.ensureVisible(
        find.widgetWithText(ChoiceChip, 'Ăn uống'),
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Ăn uống'));
      await tester.pump();
      await _scrollTo(
        tester,
        find.widgetWithText(FilledButton, 'Thêm chi tiêu'),
      );
      await tester.tap(find.text('Thêm chi tiêu'));
      await tester.pump();
      expect(find.text('Đã thêm chi tiêu'), findsOneWidget);
      await _flushToast(tester);
    });

    testWidgets('ảnh hóa đơn: chọn được, hiện thumbnail, xóa được',
        (tester) async {
      final prefs = await _mockPrefs();
      // createTempSync (đồng bộ): await createTemp (I/O thật) treo
      // trong FakeAsync zone của flutter_test.
      final tmp = Directory.systemTemp.createTempSync('receipt_scan');
      final pngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      final file = File('${tmp.path}/receipt.png')
        ..writeAsBytesSync(pngBytes);
      final oldPicker = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = _FakeImagePicker(XFile(file.path));
      addTearDown(() {
        ImagePickerPlatform.instance = oldPicker;
        tmp.deleteSync(recursive: true);
      });
      await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
      await tester.pumpAndSettle();
      await _loadTrips(tester);
      expect(find.byType(Image), findsNothing);
      await _scrollTo(tester, find.text('Quét hóa đơn'));
      await tester.tap(find.text('Quét hóa đơn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ảnh từ thư viện'));
      await tester.pump(const Duration(milliseconds: 600));
      // Chờ sheet kiểm tra trượt lên xong hẳn.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      // Quét xong mở sheet kiểm tra: kết quả mẫu sửa được trước khi lưu.
      expect(find.text('Kiểm tra hóa đơn'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('receipt_amount_field')),
            )
            .controller
            ?.text,
        '185000',
      );
      await tester.ensureVisible(find.text('Hủy'));
      await tester.pump();
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.text('Đã quét hóa đơn — kiểm tra thông tin rồi lưu nhé.'),
      );
      expect(
        find.text('Đã quét hóa đơn — kiểm tra thông tin rồi lưu nhé.'),
        findsOneWidget,
      );
      await _scrollTo(tester, find.byType(Image));
      expect(find.byType(Image), findsOneWidget);
      await tester.ensureVisible(find.byIcon(Icons.close));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(find.byType(Image), findsNothing);
      expect(
        find.text('Đã quét hóa đơn — kiểm tra thông tin rồi lưu nhé.'),
        findsNothing,
      );
      await _flushToast(tester);
    });
  });

  group('overflow 3 viewport', () {
    for (final size in const [
      Size(360, 800),
      Size(392, 851),
      Size(320, 700),
    ]) {
      testWidgets('không tràn ở ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        final prefs = await _mockPrefs();
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final guard = _OverflowGuard()..start();

        await tester.pumpWidget(_wrap(const CreateTripScreen(), prefs));
        await tester.pumpAndSettle();
        await _walkToReview(tester);
        await _scrollThrough(tester);

        await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
        await tester.pumpAndSettle();
        await _loadTrips(tester);
        // Nhập text TRƯỚC khi cuộn: ListView dispose field đã cuộn khỏi
        // màn hình nên enterText sau _scrollThrough sẽ không tìm thấy.
        await tester.enterText(find.byType(TextField).first, '50000');
        await tester.enterText(find.byType(TextField).at(1), 'Bún chả');
        await _scrollTo(tester, find.text('Ăn uống'));
        await tester.ensureVisible(
          find.widgetWithText(ChoiceChip, 'Ăn uống'),
        );
        await tester.pump();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Ăn uống'));
        await tester.pump();
        await _scrollThrough(tester);

        guard.stopAndDrain(tester);
        expect(
          guard.found,
          isEmpty,
          reason: 'Overflow ở $size: ${guard.found.join(' | ')}',
        );
      });
    }
  });





}

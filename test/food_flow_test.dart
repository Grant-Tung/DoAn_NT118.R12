import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';
import 'package:travelplanner/features/explore/presentation/food_detail_screen.dart';
import 'package:travelplanner/features/explore/presentation/food_list_screen.dart';
import 'package:travelplanner/features/saved_items/data/saved_items_repository.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';

/// luồng Ăn uống/Ăn đêm:
/// - Lọc chip Ăn đêm / Cà phê trên màn danh sách quán.
/// - Tim lưu sync `tp_v1_saved` + `MockSavedItemsRepository.recent()`.
/// - Thêm vào chuyến từ chi tiết quán thêm activity thật vào chuyến local.

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _wrap(Widget child, ProviderContainer container, {ThemeData? theme}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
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

Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProviderContainer _container(SharedPreferences prefs) {
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

/// Mọi thẻ quán đang hiện phải đúng [tag], và đủ số quán có tag đó.
void _expectOnlyTag(String tag) {
  final expected = MockCatalog.foods.where((f) => f.tags.contains(tag));
  expect(expected, isNotEmpty, reason: 'MockCatalog thiếu quán $tag');
  for (final food in MockCatalog.foods) {
    final finder = find.byKey(ValueKey('food_card_${food.id}'));
    if (food.tags.contains(tag)) {
      expect(finder, findsOneWidget, reason: '${food.id} ($tag) phải hiện');
    } else {
      expect(finder, findsNothing, reason: '${food.id} không có tag $tag');
    }
  }
}

void main() {
  setUpAll(_loadAppFonts);

  testWidgets('loc An dem roi doi chip Ca phe ra dung quan', (tester) async {
    _setSize(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    final container = _container(prefs);

    await tester.pumpWidget(
      _wrap(
        const FoodListScreen(initialTag: 'Ăn đêm', initialCity: 'Tất cả'),
        container,
      ),
    );
    await _pumpSettled(tester);

    expect(find.text('Ăn uống'), findsOneWidget);
    _expectOnlyTag('Ăn đêm');

    // Đổi chip Cà phê (chip đầu tiên mang chữ này là chip lọc; thẻ quán
    // chỉ hiện tag trong dòng phụ, không đứng riêng một Text).
    await tester.tap(find.text('Cà phê').first);
    await _pumpSettled(tester);
    _expectOnlyTag('Cà phê');
  });

  testWidgets('tim luu sync tp_v1_saved va Saved recent, bam lai thi mat', (
    tester,
  ) async {
    _setSize(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    final container = _container(prefs);
    final food = MockCatalog.foods.firstWhere((f) => f.tags.contains('Ăn đêm'));

    await tester.pumpWidget(
      _wrap(
        const FoodListScreen(initialTag: 'Ăn đêm', initialCity: 'Tất cả'),
        container,
      ),
    );
    await _pumpSettled(tester);

    final heart = find.byKey(ValueKey('food_save_${food.id}'));
    await tester.ensureVisible(heart);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(heart);
    await _pumpSettled(tester);

    // 1) Kho trên máy có entry quán.
    final stored = await LocalDemoStore().readList(LocalDemoStore.savedKey);
    final entry = stored.where((e) => e['id'] == food.id).toList();
    expect(entry, hasLength(1));
    expect(entry.single['kind'], 'food');
    expect(entry.single['name'], food.name);
    expect(entry.single['city'], food.city);
    expect(entry.single['image'], food.image);

    // 2) Màn Đã lưu (repo) thấy quán, địa điểm mẫu cũ vẫn còn.
    final repo = MockSavedItemsRepository();
    // recent() có delay 150ms giả lập — pump cho fake async trôi.
    final recentFuture = repo.recent();
    await tester.pump(const Duration(milliseconds: 300));
    final recent = await recentFuture;
    expect(recent.any((e) => e.placeId == food.id), isTrue);
    expect(recent.any((e) => e.placeId == 'p_hanoi_1'), isTrue);
    expect(recent.any((e) => e.placeId == 'p_hue_1'), isTrue);

    final overviewFuture = repo.overview();
    await tester.pump(const Duration(milliseconds: 300));
    final overview = await overviewFuture;
    expect(overview.total, recent.length);

    // 3) Bấm tim lại -> mất khỏi cả kho lẫn repo.
    await tester.tap(heart);
    await _pumpSettled(tester);
    final storedAfter = await LocalDemoStore().readList(
      LocalDemoStore.savedKey,
    );
    expect(storedAfter.any((e) => e['id'] == food.id), isFalse);

    final recentAfterFuture = repo.recent();
    await tester.pump(const Duration(milliseconds: 300));
    final recentAfter = await recentAfterFuture;
    expect(recentAfter.any((e) => e.placeId == food.id), isFalse);
    expect(recentAfter.any((e) => e.placeId == 'p_hanoi_1'), isTrue);

    // Cho timer toast (2s) chạy hết.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('chi tiet quan: them vao chuyen them activity that', (
    tester,
  ) async {
    _setSize(tester, const Size(360, 800));
    final prefs = await _mockPrefs();
    final container = _container(prefs);
    final food = MockCatalog.foods.firstWhere((f) => f.tags.contains('Ăn đêm'));

    await tester.pumpWidget(
      _wrap(FoodDetailScreen(foodId: food.id), container),
    );
    await _pumpSettled(tester);

    // Chi tiết hiện đủ thông tin quán + thanh đáy 3 nút.
    expect(find.text(food.name), findsWidgets);
    expect(find.text('Món nổi bật'), findsOneWidget);
    expect(find.text('Đánh giá của khách'), findsOneWidget);
    expect(find.byKey(const ValueKey('food_detail_save')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('food_detail_directions')),
      findsOneWidget,
    );

    // Chuyến local tải async (delay mock): đọc provider để kích hoạt
    // load rồi pump cho fake async trôi (không await trực tiếp).
    container.read(tripListProvider);
    await _pumpSettled(tester);
    expect(container.read(tripListProvider), isNotEmpty);
    final tripBefore = container.read(tripListProvider).first;
    final activitiesBefore = tripBefore.activities.length;

    await tester.tap(find.byKey(const ValueKey('food_detail_add_to_trip')));
    await _pumpSettled(tester);
    // Sheet mở: tiêu đề sheet trùng chữ với nút thanh đáy nên tìm trong sheet.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Thêm vào chuyến đi'),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(tripBefore.title),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Ngày 1'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Thêm vào Ngày 1'));
    await _pumpSettled(tester);

    expect(find.byType(BottomSheet), findsNothing);
    final tripAfter = container
        .read(tripListProvider)
        .firstWhere((t) => t.id == tripBefore.id);
    expect(tripAfter.activities.length, activitiesBefore + 1);
    final added = tripAfter.activities.last;
    expect(added.title, food.name);
    expect(added.category, 'Ăn uống');
    expect(added.costVnd, food.priceMinVnd);
    expect(added.time, '19:00'); // quán Ăn đêm -> giờ tối
    expect(added.dayIndex, 1);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('danh sach + chi tiet khong tran o 320x700 va dark mode', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 700));
    final prefs = await _mockPrefs();
    final container = _container(prefs);

    await tester.pumpWidget(
      _wrap(
        const FoodListScreen(initialTag: 'Ăn đêm', initialCity: 'Tất cả'),
        container,
        theme: AppTheme.darkTheme,
      ),
    );
    await _pumpSettled(tester);
    expect(tester.takeException(), isNull);
    _expectOnlyTag('Ăn đêm');

    final food = MockCatalog.foods.firstWhere((f) => f.tags.contains('Ăn đêm'));
    await tester.pumpWidget(
      _wrap(
        FoodDetailScreen(foodId: food.id),
        container,
        theme: AppTheme.darkTheme,
      ),
    );
    await _pumpSettled(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Thêm vào chuyến đi'), findsOneWidget);
    expect(find.text('Chỉ đường'), findsOneWidget);
  });
}

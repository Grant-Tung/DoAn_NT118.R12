import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/deeplink/deep_link_parser.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/budget/data/settlement_models.dart';
import 'package:travelplanner/features/budget/data/settlement_repository.dart';
import 'package:travelplanner/features/budget/presentation/wallet_screen.dart';
import 'package:travelplanner/features/chat/presentation/chat_detail_screen.dart';
import 'package:travelplanner/features/itinerary_export/presentation/itinerary_export_screen.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_models.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_repository.dart';
import 'package:travelplanner/features/marketplace/presentation/marketplace_screen.dart';
import 'package:travelplanner/features/quest/presentation/quest_screen.dart';
import 'package:travelplanner/features/search/data/search_models.dart';
import 'package:travelplanner/features/search/data/search_repository.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:travelplanner/features/social_location_share/presentation/social_location_screen.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/presentation/shared_trip_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Điều hướng + state: deep link chưa map, route chết /
/// fallback nhầm dữ liệu, màn thiếu loading/error/empty state, số liệu
/// ví/quyết toán đối chiếu seed Huế.
///
/// Ghi chú: cây làm việc đang được nhiều hướng sửa song song nên test này
/// chỉ dùng provider/repo mặc định (mock) hoặc override cục bộ, không dựa
/// vào thay đổi của hướng khác.
void main() {
  // Feed/Chat nay đọc bài + tin local từ SharedPreferences.
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('Deep link chưa map — location + quest checkpoint', () {
    test('travelplanner://location?lat&lng → /social-location kèm tọa độ', () {
      final route = parseDeepLinkToRoute(
        Uri.parse('travelplanner://location?lat=21.0278&lng=105.8342'),
      );
      expect(route, isNotNull);
      final uri = Uri.parse(route!);
      expect(uri.path, '/social-location');
      expect(uri.queryParameters['lat'], '21.0278');
      expect(uri.queryParameters['lng'], '105.8342');
    });

    test('travelplanner://location không tọa độ → /social-location thuần', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://location')),
        '/social-location',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://location?lat=abc')),
        '/social-location',
      );
    });

    test('QR checkpoint giữ quest + checkpoint + đáp án', () {
      final route = parseDeepLinkToRoute(
        Uri.parse(
          'travelplanner://quest/q_hn_1/checkpoint/cp1?answer=H%E1%BB%93%20Ho%C3%A0n%20Ki%E1%BA%BFm',
        ),
      );
      expect(route, isNotNull);
      final uri = Uri.parse(route!);
      expect(uri.path, '/quests');
      expect(uri.queryParameters['quest'], 'q_hn_1');
      expect(uri.queryParameters['checkpoint'], 'cp1');
      expect(uri.queryParameters['answer'], 'Hồ Hoàn Kiếm');
    });

    test('quest không checkpoint vẫn về danh sách như trước', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://quest/q1')),
        '/quests',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://quest/q1/checkpoint/cp1')),
        '/quests?quest=q1&checkpoint=cp1',
      );
    });

    test('https travelplanner.app: quest checkpoint + location', () {
      final questRoute = parseDeepLinkToRoute(
        Uri.parse(
          'https://travelplanner.app/quest/q1/checkpoint/cp2?answer=x',
        ),
      );
      final questUri = Uri.parse(questRoute!);
      expect(questUri.path, '/quests');
      expect(questUri.queryParameters['quest'], 'q1');
      expect(questUri.queryParameters['checkpoint'], 'cp2');
      expect(questUri.queryParameters['answer'], 'x');

      final locRoute = parseDeepLinkToRoute(
        Uri.parse('https://travelplanner.app/location?lat=1&lng=2'),
      );
      final locUri = Uri.parse(locRoute!);
      expect(locUri.path, '/social-location');
      expect(locUri.queryParameters['lat'], '1.0');
      expect(locUri.queryParameters['lng'], '2.0');
    });

    test('extractDeepLinkRoute trích được link location trong text', () {
      final route = extractDeepLinkRoute(
        'Gặp nhau ở đây nè travelplanner://location?lat=10.5&lng=106.7 nhé',
      );
      expect(route, isNotNull);
      expect(Uri.parse(route!).path, '/social-location');
    });
  });

  group('Fallback nhầm dữ liệu — id lạ không mở màn khác', () {
    testWidgets('chat id lạ → "Không tìm thấy hội thoại"',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ChatDetailScreen(conversationId: 'no-such-conv'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy hội thoại'), findsOneWidget);
    });

    testWidgets('chat id đúng → mở đúng hội thoại', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ChatDetailScreen(conversationId: 'conv_grunt'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy hội thoại'), findsNothing);
    });

    testWidgets('shared trip id lạ → "Không tìm thấy chuyến đi"',
        (tester) async {
      // Màn SharedTrip (hướng khác đã nối publicTripProvider): tải trip
      // thật qua repo, id lạ → màn thông báo + nút về trang chủ. Màn này
      // đọc authProvider nên cần mock SharedPreferences.
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(
            home: SharedTripDetailScreen(tripId: 'random-id'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy chuyến đi'), findsOneWidget);
      expect(find.text('Về trang chủ'), findsOneWidget);
    });

    testWidgets('shared trip id Huế → hiện đúng nội dung', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(
            home: SharedTripDetailScreen(tripId: 'trip_hue_2026'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy chuyến đi'), findsNothing);
      expect(find.text('Huế 3N2D 2026'), findsWidgets);
    });

    testWidgets('export id lạ → "Không tìm thấy chuyến đi."',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tripListProvider.overrideWith(
              () => _StubTripNotifier([_hueTrip()]),
            ),
            tripListLoadingProvider.overrideWith(
              () => TripListLoadingNotifier(false),
            ),
          ],
          child: const MaterialApp(
            home: ItineraryExportScreen(tripId: 'no-such-trip'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy chuyến đi.'), findsOneWidget);
    });
  });

  group('Loading/error/empty — không báo sai khi đang tải', () {
    testWidgets('trip list: spinner trước, danh sách sau', (tester) async {
      // TripListScreen đọc prefs (qua auth/local trips) nên cần override
      // sharedPreferencesProvider, không thì ProviderException
      // UnimplementedError.
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: TripListScreen()),
        ),
      );
      // Lần tải đầu: mock repo delay 160ms nên frame đầu phải là spinner,
      // không phải empty state "Chưa có chuyến đi nào".
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.text('Chưa có chuyến đi nào'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Huế 3N2D 2026'), findsWidgets);
    });

    testWidgets('trip detail id lạ: spinner trước, lỗi sau', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppStrings.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const TripDetailScreen(tripId: 'unknown-id'),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.text('Không tìm thấy chuyến đi'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy chuyến đi'), findsOneWidget);
    });

    testWidgets('marketplace lỗi tải → màn lỗi + nút Thử lại',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            marketplaceRepositoryProvider.overrideWithValue(
              _FailingCatalogRepository(),
            ),
          ],
          child: const MaterialApp(home: MarketplaceScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Không tải được danh mục Marketplace.'),
        findsOneWidget,
      );
      expect(find.text('Thử lại'), findsOneWidget);
      // Bấm thử lại khi repo vẫn lỗi: màn lỗi còn đó, không crash.
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(
        find.text('Không tải được danh mục Marketplace.'),
        findsOneWidget,
      );
    });

    testWidgets('tìm kiếm lỗi → câu ngắn + nút Thử lại', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            searchRepositoryProvider.overrideWithValue(
              _ThrowingSearchRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Từ khóa không khớp chuyến local nào: repo lỗi thì hiện trạng thái
      // lỗi (nếu có kết quả local, màn ưu tiên hiện kết quả local).
      await tester.enterText(find.byType(TextField).first, 'xyz123');
      // Debounce 400ms + repo lỗi ngay.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Không tải được kết quả tìm kiếm.'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Không tải được kết quả tìm kiếm.'), findsOneWidget);
    });

    testWidgets('vị trí được chia sẻ hiện thẻ tọa độ', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SocialLocationScreen(sharedLat: 21.0278, sharedLng: 105.8342),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Vị trí được chia sẻ'), findsOneWidget);
      expect(
        find.text('Vĩ độ 21.02780 · Kinh độ 105.83420'),
        findsOneWidget,
      );
      expect(find.text('Sao chép tọa độ'), findsOneWidget);
    });
  });

  group('Deep link QR quest — tự mở + nộp đáp án', () {
    testWidgets('link đúng quest/checkpoint/đáp án → hoàn thành quest',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: QuestListScreen(
              deepLinkQuestId: 'q_hn_1',
              deepLinkCheckpointId: 'cp1',
              deepLinkAnswer: 'Hồ Hoàn Kiếm',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Màn chơi tự mở + đáp án đúng (mock có 1 checkpoint) → xong.
      expect(find.text('Đã hoàn thành quest!'), findsOneWidget);
      // Toast "Hoàn thành quest!" hẹn ẩn sau 2s — tua cho timer chạy
      // xong, không thì test framework báo timer còn pending.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('link quest id lạ → toast + ở lại danh sách',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: QuestListScreen(
              deepLinkQuestId: 'no-such-quest',
              deepLinkCheckpointId: 'cp1',
              deepLinkAnswer: 'x',
            ),
          ),
        ),
      );
      // Toast tự ẩn sau 2s nên không dùng pumpAndSettle (nó tua hết thời
      // gian và toast biến mất trước khi assert).
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Không tìm thấy quest này.'), findsOneWidget);
      expect(find.text('Quest Truy Tìm'), findsOneWidget);
      // Tua cho timer ẩn toast chạy xong, không thì test framework báo
      // timer còn pending sau khi cây widget dispose.
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('Ví + quyết toán — đối chiếu số seed Huế', () {
    test('mock settlement: đúng 11 khoản, mỗi khoản 822.342đ', () async {
      final repo = MockSettlementRepository();
      final debts = await repo.getSettlements('trip_hue_2026');
      expect(debts.length, 11);
      for (final d in debts) {
        expect(d.amountVnd, 822342);
      }
      expect(
        debts.fold<int>(0, (s, d) => s + d.amountVnd),
        11 * 822342,
      );
    });

    test('mock budget: tổng 9.868.104, mỗi người 822.342, 12 người',
        () async {
      final repo = MockSettlementRepository();
      final budget = await repo.getBudget('trip_hue_2026');
      expect(budget.totalVnd, 9868104);
      expect(budget.perPersonVnd, 822342);
      expect(budget.memberCount, 12);
      expect(budget.byCategory['Ăn uống'], 2680000);
      expect(budget.byCategory['Di chuyển'], 158000);
      expect(budget.byCategory['Hoạt động'], 2900000);
      expect(budget.byCategory['Khác'], 4130104);
      expect(
        budget.byCategory.values.fold<int>(0, (s, v) => s + v),
        9868104,
      );
    });

    test('gộp quyết toán qua mọi trip: tung nợ kimdidau 664.348đ, '
        'không trùng', () {
      const names = {'tung': 'Tùng', 'kimdidau': 'Kim'};
      final merged = mergeSettlementItems(
        [
          (
            [
              const SettlementDebt(
                fromUserId: 'tung',
                toUserId: 'kimdidau',
                amountVnd: 664348,
              ),
            ],
            'Huế 3N2D 2026',
          ),
          (
            [
              const SettlementDebt(
                fromUserId: 'tung',
                toUserId: 'kimdidau',
                amountVnd: 664348,
              ),
            ],
            'Huế 3N2D 2026',
          ),
        ],
        names,
      );
      expect(merged.length, 1);
      expect(merged.first.from, 'Tùng');
      expect(merged.first.to, 'Kim');
      expect(merged.first.amountVnd, 664348);
    });

    testWidgets('wallet: thẻ tổng khớp phân bổ, không Sao/AI Credits', (tester) async {
      // WalletScreen đọc authProvider nên cần mock SharedPreferences.
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: WalletScreen()),
        ),
      );
      await tester.pumpAndSettle();
      // _walletAllSettlementsProvider gọi getSettlements từng trip (mock
      // delay 150ms) — tua thêm cho các timer chạy xong, không thì test
      // framework báo timer còn pending.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('AI Credits'), findsNothing);
      expect(find.text('Sao'), findsNothing);
      // Thẻ tổng tính từ phân bổ Huế 9.868.104đ (cùng nguồn biểu đồ)
      // + quyết toán tổng hợp qua mọi trip: 11 người nợ tung.
      expect(find.text('9,87 Tr đ'), findsOneWidget);
      // biểu đồ + lịch sử giao dịch đẩy quyết toán xuống dưới
      // viewport — cuộn tới trước khi assert (finder bỏ qua offstage).
      await tester.scrollUntilVisible(find.text('Kim → Công Tùng'), 300);
      await tester.pumpAndSettle();
      expect(find.text('Kim → Công Tùng'), findsOneWidget);
      expect(find.text('822 N đ · Nhắc'), findsWidgets);
    });
  });
}

/// Mock SharedPreferences cho các màn đọc authProvider/prefsService.
Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

/// TripNotifier cố định cho test: trả danh sách cho trước, không gọi
/// repository (tránh load async đè state).
class _StubTripNotifier extends TripNotifier {
  _StubTripNotifier(this._trips);

  final List<Trip> _trips;

  @override
  List<Trip> build() => _trips;
}

Trip _hueTrip() => const Trip(
      id: 'trip_hue_2026',
      title: 'Huế 3N2D 2026',
      dateRangeLabel: '13.11 → 15.11.2026',
      destinations: ['Huế'],
      dayCount: 3,
      budgetLimitVnd: 12000000,
      inviteCode: 'HUE2026',
      activities: [],
      expenses: [],
      members: [],
      notes: [],
      memoryLabels: [],
    );

/// Repo marketplace chỉ lỗi ở getCatalog (danh mục là dữ liệu chính).
class _FailingCatalogRepository extends MockMarketplaceRepository {
  @override
  Future<List<MarketplaceItem>> getCatalog() async {
    throw Exception('catalog boom');
  }
}

/// Repo tìm kiếm luôn lỗi (cả searchAll lẫn searchUsers).
class _ThrowingSearchRepository implements SearchRepository {
  @override
  Future<SearchResults> searchAll(String query) async {
    throw Exception('search boom');
  }

  @override
  Future<List<SearchUser>> searchUsers(String query) async {
    throw Exception('search boom');
  }

  @override
  Future<List<SearchUser>> discoverUsers() async => const [];

  @override
  Future<String> blockUser(String userId) async => throw Exception('x');

  @override
  Future<void> unblockUser(String blockId) async {}
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/config/env_config.dart';
import 'package:travelplanner/core/network/dio_client.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/storage/secure_storage_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/data/auth_repository.dart';
import 'package:travelplanner/features/chat/data/chat_repository.dart';
import 'package:travelplanner/features/explore/data/explore_repository.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_repository.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemorySecureStorage implements SecureStorageService {
  String? _access;
  String? _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> clearTokens() async {
    _access = null;
    _refresh = null;
  }
}

void main() {
  testWidgets(
    'Live backend E2E: tung/demo1234 & Hue 9.868.104d (822.342d/person)',
    (tester) async {
      if (EnvConfig.useMock || EnvConfig.apiBaseUrl.isEmpty) {
        return;
      }

      HttpOverrides.global = null;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = _InMemorySecureStorage();
      final dioClient = DioClient(storage);

      final tripRepo = RemoteTripRepository(dioClient);
      late String hueId;

      await tester.runAsync(() async {
        final authRepo = RemoteAuthRepository(dioClient, storage);
        final user = await authRepo.loginWithEmail(
          email: 'tung',
          password: 'demo1234',
        );
        expect(user.username, 'tung');

        final exploreRepo = RemoteExploreRepository(dioClient);
        final places = await exploreRepo.getPlaces(city: 'Hà Nội');
        expect(places, isNotEmpty);
        final saved = await exploreRepo.toggleSavePlace(
          places.first.id,
          currentlySaved: false,
        );
        expect(saved, isTrue);
        final removed = await exploreRepo.toggleSavePlace(
          places.first.id,
          currentlySaved: true,
        );
        expect(removed, isFalse);

        final foods = await exploreRepo.getFoods(city: 'Hà Nội');
        expect(foods, isNotEmpty);
        final weather = await exploreRepo.getWeather('Hà Nội');
        expect(weather.city, 'Hà Nội');

        final feedRepo = RemoteFeedRepository(dioClient);
        final posts = await feedRepo.getForYouPosts();
        expect(posts, isNotEmpty);
        final topUsers = await feedRepo.getTopActiveUsers();
        expect(topUsers, isA<List>());

        final trips = await tripRepo.getTrips();
        final hue = trips.firstWhere((t) => t.title.contains('Huế'));
        hueId = hue.id;
        expect(hue.totalExpenseVnd, 9868104);
        expect(hue.perPersonVnd, 822342);
        expect(hue.expenses.length, 4);

        final wallet = await tripRepo.getWallet();
        expect(wallet.aiCredits, 5);
        final aiSteps = await tripRepo.generateAiTrip(
          destination: 'Hà Nội',
          days: 3,
          style: 'Ẩm thực',
        );
        expect(aiSteps, isNotEmpty);
        final walletAfterAi = await tripRepo.getWallet();
        expect(walletAfterAi.aiCredits, 5);

        final chatRepo = RemoteChatRepository(dioClient);
        final convs = await chatRepo.getConversations();
        expect(convs, isA<List>());

        final mktRepo = RemoteMarketplaceRepository(dioClient);
        final catalog = await mktRepo.getCatalog();
        expect(catalog, isNotEmpty);
      });

      // Render TripDetailScreen với dữ liệu live của chuyến Huế và mở tab Chi tiêu
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          dioClientProvider.overrideWithValue(dioClient),
          tripRepositoryProvider.overrideWithValue(tripRepo),
        ],
      );
      addTearDown(container.dispose);
      await tester.runAsync(() => container.read(tripListProvider.notifier).load());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: const Locale('vi'),
            supportedLocales: AppStrings.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: TripDetailScreen(tripId: hueId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chi tiêu'));
      await tester.pumpAndSettle();
      expect(find.text('9.868.104đ'), findsOneWidget);
      expect(find.textContaining('822.342đ/người'), findsOneWidget);
      expect(find.textContaining('4 khoản chi'), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}

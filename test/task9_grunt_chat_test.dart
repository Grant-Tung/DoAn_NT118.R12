import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/config/env_config.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/assistant/data/assistant_repository.dart';
import 'package:travelplanner/features/assistant/data/grunt_engine.dart';
import 'package:travelplanner/features/chat/data/chat_repository.dart';
import 'package:travelplanner/features/chat/presentation/chat_detail_screen.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';

/// Task 9 (phần 1) — Chat trợ lý Grunt:
/// - Không có cấu hình AI (`AI_API_KEY`/`AI_BASE_URL`/`AI_MODEL` rỗng)
///   thì Grunt trả lời bằng bộ local đúng ngữ cảnh, gợi ý quán/địa
///   điểm thật từ MockCatalog kèm id mở được `/food/:id`, `/place/:id`.
/// - API thật chỉ gọi khi đủ 3 cấu hình; lỗi/timeout tự về local.
/// - UI: chip gợi ý gửi được, hiệu ứng đang gõ ~700ms, thẻ gợi ý hiện
///   và bấm mở đúng màn chi tiết.
void main() {
  group('Cấu hình AI qua --dart-define', () {
    test('mặc định rỗng, chưa đủ cấu hình thì không gọi API thật', () {
      expect(EnvConfig.aiApiKey, isEmpty);
      expect(EnvConfig.aiBaseUrl, isEmpty);
      expect(EnvConfig.aiModel, isEmpty);
      expect(EnvConfig.hasAiConfig, isFalse);
    });
  });

  group('Bộ phản hồi local của Grunt (không cần key)', () {
    const engine = GruntLocalEngine();

    test('hỏi ăn đêm Huế nhắc quán Huế thật từ catalog', () {
      final reply = engine.reply('Tối nay ăn gì ở Huế?');
      final hueNightFoods = MockCatalog.foodsByCity('Huế')
          .where((f) => f.tags.contains('Ăn đêm'))
          .toList();

      expect(reply.city, 'Huế');
      expect(reply.fromRemote, isFalse);
      expect(reply.text, contains('Huế'));
      // Ít nhất một quán ăn đêm thật của Huế xuất hiện trong câu trả lời.
      expect(
        hueNightFoods.any((f) => reply.text.contains(f.name)),
        isTrue,
        reason: 'Câu trả lời phải nhắc quán Huế thật: ${reply.text}',
      );
      // Thẻ gợi ý đều là quán Huế có id thật, route /food/:id.
      expect(reply.suggestions, isNotEmpty);
      for (final s in reply.suggestions) {
        expect(s.kind, GruntSuggestionKind.food);
        expect(s.route, '/food/${s.id}');
        expect(MockCatalog.foodById(s.id)?.city, 'Huế');
      }
    });

    test('gõ không dấu vẫn hiểu ăn đêm Đà Lạt', () {
      final reply = engine.reply('an dem o da lat co gi ngon');
      expect(reply.city, 'Đà Lạt');
      expect(reply.suggestions, isNotEmpty);
      expect(
        reply.suggestions.every(
          (s) => MockCatalog.foodById(s.id)?.city == 'Đà Lạt',
        ),
        isTrue,
      );
    });

    test('địa điểm đẹp Hà Nội gợi ý place thật, route /place/:id', () {
      final reply = engine.reply('Địa điểm đẹp ở Hà Nội');
      expect(reply.city, 'Hà Nội');
      expect(reply.suggestions, isNotEmpty);
      for (final s in reply.suggestions) {
        expect(s.kind, GruntSuggestionKind.place);
        expect(s.route, '/place/${s.id}');
        expect(MockCatalog.placeById(s.id)?.city, 'Hà Nội');
      }
    });

    test('lịch trình 3 ngày Đà Lạt xếp theo ngày kèm thẻ gợi ý', () {
      final reply = engine.reply('Lịch trình 3 ngày ở Đà Lạt');
      expect(reply.city, 'Đà Lạt');
      expect(reply.text, contains('Ngày 1'));
      expect(reply.text, contains('Ngày 3'));
      expect(reply.suggestions, isNotEmpty);
    });

    test('ngân sách 5 triệu Hà Nội chia khoản và gợi ý quán rẻ', () {
      final reply = engine.reply('Ngân sách 5 triệu đi Hà Nội');
      expect(reply.city, 'Hà Nội');
      expect(reply.text, contains('5 triệu'));
      expect(reply.text, contains('Lưu trú'));
      expect(reply.text, contains('Ăn uống'));
      expect(reply.suggestions, isNotEmpty);
      expect(
        reply.suggestions.every(
          (s) => MockCatalog.foodById(s.id)?.city == 'Hà Nội',
        ),
        isTrue,
      );
    });

    test('nhớ thành phố của lượt trước khi câu hỏi không nhắc tên', () {
      final reply = engine.reply('Còn ăn đêm thì sao?', contextCity: 'Huế');
      expect(reply.city, 'Huế');
      expect(
        reply.suggestions.every(
          (s) => MockCatalog.foodById(s.id)?.city == 'Huế',
        ),
        isTrue,
      );
    });

    test('câu hỏi lạ vẫn trả lời thân thiện kèm gợi ý', () {
      final reply = engine.reply('Grunt ơi bạn làm được gì?');
      expect(reply.text, isNotEmpty);
      expect(reply.suggestions, isNotEmpty);
    });
  });

  group('GruntAssistantService: API thật tùy chọn, fallback local', () {
    test('thiếu cấu hình thì không gọi mạng, trả lời local', () async {
      var calls = 0;
      final service = GruntAssistantService(
        httpPost: (url, {headers, body}) async {
          calls++;
          throw StateError('không được gọi khi thiếu cấu hình');
        },
      );
      final reply = await service.reply('Tối nay ăn gì ở Huế?');
      expect(calls, 0);
      expect(reply.fromRemote, isFalse);
      expect(reply.suggestions, isNotEmpty);
    });

    test('đủ cấu hình thì POST đúng URL/model/key do người dùng cấp', () async {
      Uri? seenUrl;
      Map<String, String>? seenHeaders;
      Object? seenBody;
      final service = GruntAssistantService(
        apiKey: 'test-key',
        baseUrl: 'https://example.invalid/v1/chat',
        model: 'test-model',
        httpPost: (url, {headers, body}) async {
          seenUrl = url;
          seenHeaders = headers;
          seenBody = body;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'Grunt trả lời từ API thật.'},
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        },
      );

      final reply = await service.reply('Tối nay ăn gì ở Huế?');

      expect(seenUrl.toString(), 'https://example.invalid/v1/chat');
      expect(seenHeaders?['Authorization'], 'Bearer test-key');
      final decoded = jsonDecode(seenBody as String) as Map<String, dynamic>;
      expect(decoded['model'], 'test-model');
      expect(reply.fromRemote, isTrue);
      expect(reply.text, 'Grunt trả lời từ API thật.');
      // Thẻ gợi ý vẫn lấy từ catalog local để bấm mở được.
      expect(reply.suggestions, isNotEmpty);
    });

    test('API lỗi hoặc trả mã lỗi thì lặng lẽ về local', () async {
      final throwing = GruntAssistantService(
        apiKey: 'k',
        baseUrl: 'https://example.invalid/chat',
        model: 'm',
        httpPost: (url, {headers, body}) async => throw StateError('mất mạng'),
      );
      final badStatus = GruntAssistantService(
        apiKey: 'k',
        baseUrl: 'https://example.invalid/chat',
        model: 'm',
        httpPost: (url, {headers, body}) async => http.Response('error', 500),
      );

      for (final service in [throwing, badStatus]) {
        final reply = await service.reply('Tối nay ăn gì ở Huế?');
        expect(reply.fromRemote, isFalse);
        expect(reply.text, contains('Huế'));
        expect(reply.suggestions, isNotEmpty);
      }
    });

    test('API quá thời gian chờ thì về local', () async {
      final service = GruntAssistantService(
        apiKey: 'k',
        baseUrl: 'https://example.invalid/chat',
        model: 'm',
        // Rút ngắn thời gian chờ để test không phải đợi 8 giây thật.
        timeout: const Duration(milliseconds: 50),
        httpPost: (url, {headers, body}) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return http.Response('{}', 200);
        },
      );
      final reply = await service.reply('Ăn đêm ở Đà Lạt có gì ngon?');
      expect(reply.fromRemote, isFalse);
      expect(reply.city, 'Đà Lạt');
    });

    test('repository askGrunt không key trả lời đúng ngữ cảnh', () async {
      final reply = await MockAssistantRepository().askGrunt(
        'Tối nay ăn gì ở Huế?',
      );
      expect(reply.fromRemote, isFalse);
      expect(reply.suggestions, isNotEmpty);
    });
  });

  group('UI chat Grunt', () {
    Future<void> pumpGruntChat(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/chat/conv_grunt',
        routes: [
          GoRoute(
            path: '/chat/:id',
            builder: (_, state) =>
                ChatDetailScreen(conversationId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/food/:id',
            builder: (_, state) => Scaffold(
              body: Center(child: Text('food:${state.pathParameters['id']}')),
            ),
          ),
          GoRoute(
            path: '/place/:id',
            builder: (_, state) => Scaffold(
              body: Center(child: Text('place:${state.pathParameters['id']}')),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(MockChatRepository()),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      // Chờ danh sách hội thoại mock tải xong.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump();
    }

    testWidgets('chip gợi ý gửi được, có đang gõ rồi hiện thẻ gợi ý', (
      tester,
    ) async {
      await pumpGruntChat(tester);

      // Chip câu hỏi nhanh hiện trên màn Grunt.
      expect(find.text('Tối nay ăn gì ở Huế?'), findsOneWidget);
      expect(find.text('Lịch trình 3 ngày ở Đà Lạt'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('grunt-chip-0')));
      await tester.pump();

      // Câu hỏi đã gửi và Grunt đang gõ (~700ms).
      expect(find.text('Grunt đang gõ…'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();

      // Hết đang gõ, câu trả lời nhắc Huế và thẻ quán gợi ý hiện.
      expect(find.text('Grunt đang gõ…'), findsNothing);
      final hueNightFood = MockCatalog.foodsByCity('Huế')
          .firstWhere((f) => f.tags.contains('Ăn đêm'));
      expect(find.textContaining('Ăn đêm ở Huế'), findsWidgets);
      final suggestionCards = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('grunt-suggestion-'),
      );
      expect(suggestionCards, findsWidgets);

      // Bấm thẻ gợi ý đầu tiên mở đúng màn chi tiết quán.
      await tester.ensureVisible(suggestionCards.first);
      await tester.pump();
      await tester.tap(suggestionCards.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('food:f_hue_'), findsOneWidget);
      expect(hueNightFood.city, 'Huế');
    });

    testWidgets('gõ tay hỏi ăn đêm Đà Lạt nhận gợi ý quán Đà Lạt', (
      tester,
    ) async {
      await pumpGruntChat(tester);

      await tester.enterText(
        find.byType(TextField),
        'Ăn đêm ở Đà Lạt có gì ngon?',
      );
      await tester.tap(find.byIcon(LucideIcons.send));
      await tester.pump();
      expect(find.text('Grunt đang gõ…'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();

      expect(find.textContaining('Ăn đêm ở Đà Lạt'), findsWidgets);
      // Quán ăn đêm Đà Lạt thật từ catalog xuất hiện trên thẻ gợi ý.
      final daLatNightNames = MockCatalog.foodsByCity('Đà Lạt')
          .where((f) => f.tags.contains('Ăn đêm'))
          .map((f) => f.name);
      expect(
        daLatNightNames.any((name) => find.text(name).evaluate().isNotEmpty),
        isTrue,
      );
    });
  });
}

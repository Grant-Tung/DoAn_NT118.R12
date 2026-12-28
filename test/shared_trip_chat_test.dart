import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/features/chat/application/chat_provider.dart';
import 'package:travelplanner/features/chat/data/chat_models.dart';
import 'package:travelplanner/features/chat/data/chat_repository.dart';
import 'package:travelplanner/features/chat/data/trip_group_chat.dart';
import 'package:travelplanner/features/chat/presentation/chat_detail_screen.dart';
import 'package:travelplanner/features/chat/presentation/chat_inbox_screen.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';

/// nhóm chat theo chuyến đi.
///
/// - Mỗi chuyến chung có phòng riêng gắn `tripId`, hiện trong danh sách
///   Chat và mở được từ chi tiết chuyến qua `ensureTripChat`.
/// - Phòng có danh sách thành viên của chuyến + tin nhắn mẫu tự nhiên.
/// - Gửi tin mới lưu local vào `tp_v1_messages`; instance repository
///   mới (như tắt/mở lại app) đọc lại vẫn còn, tin mẫu không trùng lặp,
///   và tin của chuyến này không lẫn sang phòng chuyến khác.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ChatConversation roomOf(List<ChatConversation> convs, String tripId) =>
      convs.firstWhere((c) => c.tripId == tripId);

  test('danh sách Chat có phòng riêng cho từng chuyến chung', () async {
    final convs = await MockChatRepository().getConversations();

    final hue = roomOf(convs, 'trip_hue_2026');
    expect(hue.id, tripChatConversationId('trip_hue_2026'));
    expect(hue.title, 'Nhóm Huế 3N2D 2026');
    expect(hue.category, 'Nhóm');
    // Đúng 12 thành viên thật của chuyến Huế (khớp chi tiết chuyến),
    // không tự cộng thêm mình; tên đã bỏ "(Chủ trip)".
    expect(hue.memberNames, hasLength(12));
    expect(hue.memberNames.first, 'Kim');
    expect(hue.memberNames, contains('Kim'));
    expect(hue.memberNames.any((n) => n.contains('Chủ trip')), isFalse);
    // Tin mẫu tự nhiên theo chuyến: nhắc Huế, người gửi là thành viên,
    // id seed_ cố định và không trùng nhau.
    expect(hue.messages.length, greaterThanOrEqualTo(4));
    expect(hue.messages.every((m) => m.id.startsWith('seed_')), isTrue);
    expect(
      hue.messages.map((m) => m.id).toSet(),
      hasLength(hue.messages.length),
    );
    expect(
      hue.messages.any((m) => m.text.contains('nón lá')),
      isTrue,
      reason: 'tin mẫu Huế phải nhắc nón lá như nhóm Huế cũ',
    );
    expect(hue.lastMessage, 'Kim: Mọi người nhớ mang nón lá nhé!');

    // Chuyến chung khác có phòng riêng, thành viên/tin mẫu riêng.
    final danang = roomOf(convs, 'trip_danang_hoian_2026');
    expect(danang.id, isNot(hue.id));
    expect(danang.memberNames, contains('Matchaa'));
    expect(danang.messages.any((m) => m.text.contains('nón lá')), isFalse);
    expect(roomOf(convs, 'trip_sapa_2026').memberNames, contains('Maya'));
  });

  test('gửi tin trong nhóm Huế: lưu tp_v1_messages, đọc lại còn nguyên, '
      'không trùng tin mẫu, không lẫn sang chuyến khác', () async {
    final repo = MockChatRepository();
    final before = roomOf(await repo.getConversations(), 'trip_hue_2026');
    final seedCount = before.messages.length;

    final res = await repo.sendMessage(
      convId: before.id,
      text: 'Tối nay mình ghé chè Hẻm nhé mọi người!',
      isAi: false,
      tripId: 'trip_hue_2026',
    );
    expect(res.aiReply, isNull);
    expect(res.userMessage.id, startsWith('usr_'));
    expect(res.userMessage.isMe, isTrue);
    expect(res.userMessage.senderName, 'Công Tùng');

    // Đã ghi vào SharedPreferences dưới key tp_v1_messages kèm tripId.
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(LocalDemoStore.messagesKey);
    expect(raw, contains('trip_hue_2026'));
    expect(raw, contains('chè Hẻm'));

    // Instance mới (mở lại app): tin còn đúng 1 bản, tin mẫu giữ nguyên
    // số lượng (seed nằm trong code, không ghi prefs nên không nhân đôi).
    final reloaded = await MockChatRepository().getConversations();
    final hue = roomOf(reloaded, 'trip_hue_2026');
    expect(hue.messages, hasLength(seedCount + 1));
    expect(
      hue.messages.where((m) => m.text.contains('chè Hẻm')),
      hasLength(1),
    );
    expect(hue.messages.last.text, contains('chè Hẻm'));
    expect(hue.messages.last.isMe, isTrue);
    expect(hue.unreadCount, 0);

    // Đọc lại lần nữa vẫn không tăng số tin.
    final again = roomOf(
      await MockChatRepository().getConversations(),
      'trip_hue_2026',
    );
    expect(again.messages, hasLength(seedCount + 1));

    // Phòng chuyến khác không có tin vừa gửi ở nhóm Huế.
    final danang = roomOf(reloaded, 'trip_danang_hoian_2026');
    expect(danang.messages.any((m) => m.text.contains('chè Hẻm')), isFalse);
  });

  test('ensureTripChat mở đúng phòng của chuyến, kể cả chuyến tự tạo '
      'đi một mình', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(chatProvider.notifier);

    final hueId = await notifier.ensureTripChat('trip_hue_2026');
    expect(hueId, tripChatConversationId('trip_hue_2026'));
    // Mở lại lần nữa vẫn đúng một phòng, không thêm bản sao.
    expect(await notifier.ensureTripChat('trip_hue_2026'), hueId);
    expect(
      container.read(chatProvider).where((c) => c.tripId == 'trip_hue_2026'),
      hasLength(1),
    );

    // Chuyến người dùng tự tạo (chỉ có Công Tùng) vẫn có phòng riêng.
    final created = await MockTripRepository().createTrip(
      title: 'Đà Lạt cuối tuần',
      destinations: ['Đà Lạt'],
      dayCount: 2,
      budgetLimitVnd: 4000000,
    );
    final roomId = await notifier.ensureTripChat(created.id);
    expect(roomId, tripChatConversationId(created.id));
    final room = container
        .read(chatProvider)
        .firstWhere((c) => c.id == roomId);
    expect(room.memberNames, ['Công Tùng']);
    expect(room.messages, isNotEmpty);

    // Gửi tin vào phòng chuyến tự tạo rồi đọc lại bằng repository mới.
    await notifier.sendMessage(roomId!, 'Nhớ đặt xe lên Đà Lạt sớm nhé');
    final reloaded = await MockChatRepository().getTripGroupConversation(
      created.id,
    );
    expect(reloaded, isNotNull);
    expect(
      reloaded!.messages.where((m) => m.text.contains('đặt xe')),
      hasLength(1),
    );

    // Chuyến không tồn tại thì không mở phòng giả.
    expect(await notifier.ensureTripChat('trip_khong_co'), isNull);
  });

  testWidgets('mở phòng chat Huế: thấy thành viên + tin mẫu, gửi tin mới',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: ChatDetailScreen(
            conversationId: 'tripchat_trip_hue_2026',
          ),
        ),
      ),
    );
    // Chờ tải danh sách hội thoại (gồm nhóm chuyến) xong.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Nhóm Huế 3N2D 2026'), findsOneWidget);
    expect(find.text('12 thành viên'), findsOneWidget);
    expect(find.text('Kim'), findsWidgets);
    expect(find.textContaining('lịch trình Huế đã chốt'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'Mình tới ga Huế rồi nhé!',
    );
    await tester.tap(find.byType(IconButton).last);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Mình tới ga Huế rồi nhé!'), findsOneWidget);
    expect(find.textContaining('Công Tùng · Vừa xong'), findsOneWidget);

    // Tin vừa gửi đã nằm trong tp_v1_messages, đọc lại còn nguyên.
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(LocalDemoStore.messagesKey),
      contains('Mình tới ga Huế rồi nhé!'),
    );
    // Repository có delay mock: chạy async thật để không kẹt fake async.
    final reloaded = await tester.runAsync(
      () => MockChatRepository().getTripGroupConversation('trip_hue_2026'),
    );
    expect(
      reloaded!.messages.where((m) => m.text.contains('ga Huế')),
      hasLength(1),
    );
  });

  testWidgets('danh sách Chat hiện các nhóm chuyến kèm số thành viên',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ChatInboxScreen())),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Nhóm Huế 3N2D 2026'), findsOneWidget);
    expect(find.textContaining('12 thành viên'), findsOneWidget);
    expect(find.text('Nhóm Đà Nẵng – Hội An 4N3Đ'), findsOneWidget);
  });
}

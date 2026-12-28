import '../../../core/storage/local_demo_store.dart';
import '../../trip_detail/data/trip_models.dart';
import 'chat_models.dart';

/// Nhóm chat gắn với một chuyến đi.
///
/// Mỗi chuyến có một phòng riêng, id hội thoại suy ra từ `tripId` nên mở
/// từ danh sách Chat hay từ nút Chat ở chi tiết chuyến đều vào đúng một
/// phòng. Tin nhắn mẫu nằm sẵn trong code (id `seed_...`) và không bao
/// giờ ghi vào SharedPreferences, nên tắt/mở lại app không bị trùng tin.
/// Chỉ tin người dùng gửi mới lưu local ở `tp_v1_messages`, kèm `tripId`
/// để phòng của chuyến này không lẫn tin của chuyến khác.

/// Id hội thoại của phòng chat thuộc chuyến [tripId].
String tripChatConversationId(String tripId) => 'tripchat_$tripId';

/// Tên hiển thị của thành viên: bỏ hậu tố vai trò kiểu "(Chủ trip)".
String cleanMemberName(String name) =>
    name.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();

/// Danh sách thành viên hiển thị trong phòng: đúng danh sách thành
/// viên thật của chuyến ([Trip.members]), không tự cộng thêm mình —
/// trước đây cộng "Công Tùng" lên đầu nên chuyến Huế chi tiết hiện
/// 12 mà header chat hiện 13. Bỏ hậu tố vai trò, không trùng tên.
List<String> tripChatMemberNames(Trip trip) {
  final names = <String>[];
  for (final member in trip.members) {
    final name = cleanMemberName(member.name);
    if (name.isNotEmpty && !names.contains(name)) names.add(name);
  }
  return names;
}

/// Tin nhắn mẫu tự nhiên theo chuyến: nhắc đúng điểm đến, hoạt động đầu
/// tiên trong lịch trình và ghi chú của chuyến. Id cố định theo chuyến
/// nên mỗi lần đọc lại vẫn là đúng các tin này, không sinh thêm bản sao.
List<ChatMessage> seedTripMessages(Trip trip) {
  final me = LocalDemoStore.activeUserDisplayName;
  final members = [
    for (final m in trip.members) cleanMemberName(m.name),
  ].where((n) => n.isNotEmpty && n != me).toList();
  final destination = trip.destinations.isNotEmpty
      ? trip.destinations.join(' – ')
      : trip.title;
  final firstActivity = trip.activities.isNotEmpty
      ? trip.activities.first.title
      : null;
  final note = trip.notes.isNotEmpty ? trip.notes.first.text : null;

  ChatMessage seed(int index, String sender, String text, String time) =>
      ChatMessage(
        id: 'seed_${trip.id}_msg$index',
        senderName: sender,
        isMe: sender == me,
        text: text,
        timeLabel: time,
      );

  // Chuyến chỉ có mình: phòng vẫn mở được để ghi lại kế hoạch, một tin
  // mở đầu của chính mình thay vì bịa thêm thành viên.
  if (members.isEmpty) {
    return [
      seed(
        1,
        me,
        'Mình tạo phòng này để ghi lại kế hoạch cho chuyến $destination. '
            'Có thay đổi gì mình sẽ nhắn vào đây để khỏi trôi mất.',
        '09:00',
      ),
    ];
  }

  final owner = members.first;
  final second = members.length > 1 ? members[1] : owner;
  final third = members.length > 2 ? members[2] : second;
  final reminder = switch (destination) {
    final d when d.contains('Huế') => 'Mọi người nhớ mang nón lá nhé!',
    final d when d.contains('Hội An') =>
      'Tối mình thả đèn hoa đăng ở phố cổ nhé, mọi người đừng về khách sạn sớm!',
    final d when d.contains('Sa Pa') =>
      'Sa Pa lạnh dưới 10 độ, mọi người nhớ mang áo ấm thật dày nhé!',
    _ => 'Mọi người kiểm tra lại giấy tờ và sạc dự phòng trước khi đi nhé!',
  };

  return [
    seed(
      1,
      owner,
      firstActivity == null
          ? 'Mọi người ơi, lịch trình $destination mình đã chốt rồi nhé!'
          : 'Mọi người ơi, lịch trình $destination đã chốt rồi nhé. '
                'Ngày đầu mình bắt đầu với $firstActivity.',
      '09:12',
    ),
    seed(
      2,
      second,
      'Ok ạ, mình vừa xem lịch trình rồi. Cần mang theo gì đặc biệt không?',
      '09:15',
    ),
    seed(
      3,
      third,
      note == null
          ? 'Mình đặt nhắc lịch rồi, tới giờ mình sẽ gọi mọi người dậy.'
          : 'Nhắc nhẹ cả nhóm: $note.',
      '09:18',
    ),
    seed(
      4,
      me,
      'Mình đã lưu lịch trình rồi, có thay đổi gì mọi người cứ nhắn vào '
          'đây nhé.',
      '09:20',
    ),
    seed(5, owner, reminder, '14:20'),
  ];
}

/// Tin người dùng đã gửi trong phòng của chuyến [tripId], đọc từ
/// `tp_v1_messages`. Lọc đúng `tripId`, bỏ bản trùng id (nếu có) và giữ
/// thứ tự đã lưu.
Future<List<ChatMessage>> storedTripMessages(
  LocalDemoStore store,
  String tripId,
) async {
  final items = await store.readList(LocalDemoStore.messagesKey);
  final seen = <String>{};
  final messages = <ChatMessage>[];
  for (final item in items) {
    if (item['tripId'] != tripId) continue;
    final message = ChatMessage.fromJson(item);
    if (message.id.isEmpty || message.text.isEmpty) continue;
    if (!seen.add(message.id)) continue;
    messages.add(message);
  }
  return messages;
}

/// Dựng hội thoại phòng chat của một chuyến: tin mẫu trong code đứng
/// trước, tin người dùng đã gửi (đọc lại từ máy) nối tiếp sau.
Future<ChatConversation> buildTripGroupConversation(
  Trip trip,
  LocalDemoStore store,
) async {
  final seed = seedTripMessages(trip);
  final stored = await storedTripMessages(store, trip.id);
  final seedIds = seed.map((m) => m.id).toSet();
  final messages = [
    ...seed,
    ...stored.where((m) => !seedIds.contains(m.id)),
  ];
  final last = messages.last;
  return ChatConversation(
    id: tripChatConversationId(trip.id),
    title: 'Nhóm ${trip.title}',
    lastMessage: last.isMe ? last.text : '${last.senderName}: ${last.text}',
    timeLabel: last.timeLabel,
    category: 'Nhóm',
    // Chưa gửi tin nào thì còn tin mẫu chưa đọc; đã nhắn vào phòng thì
    // coi như đã xem hết.
    unreadCount: stored.isNotEmpty
        ? 0
        : switch (trip.id) {
            'trip_hue_2026' => 2,
            'trip_danang_hoian_2026' => 1,
            _ => 0,
          },
    tripId: trip.id,
    memberNames: tripChatMemberNames(trip),
    messages: messages,
  );
}

/// Phòng chat của các chuyến chung (từ 2 thành viên trở lên) để hiện
/// trong danh sách Chat. Chuyến đi một mình chỉ mở phòng từ chi tiết
/// chuyến, không làm chật hộp thư.
Future<List<ChatConversation>> loadTripGroupConversations(
  List<Trip> trips,
  LocalDemoStore store,
) async {
  final groups = <ChatConversation>[];
  for (final trip in trips) {
    if (trip.members.length < 2) continue;
    groups.add(await buildTripGroupConversation(trip, store));
  }
  return groups;
}

/// Gửi một tin vào phòng của chuyến [tripId] và lưu local ngay vào
/// `tp_v1_messages` (id `usr_...`, người gửi Công Tùng) để tắt app mở
/// lại vẫn còn.
Future<ChatMessage> persistTripMessage(
  LocalDemoStore store, {
  required String tripId,
  required String text,
}) async {
  final message = ChatMessage(
    id: LocalDemoStore.newUserId(),
    senderName: LocalDemoStore.activeUserDisplayName,
    isMe: true,
    text: text,
    timeLabel: 'Vừa xong',
  );
  await store.upsert(LocalDemoStore.messagesKey, {
    ...message.toJson(),
    'tripId': tripId,
    'conversationId': tripChatConversationId(tripId),
  });
  return message;
}

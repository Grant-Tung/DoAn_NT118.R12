/// Nhóm model `ChatConversation`, `ChatMessage`, `AssistantProposal`.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderName,
    required this.isMe,
    required this.text,
    required this.timeLabel,
    this.proposalTitle,
    this.proposalSubtitle,
  });

  final String id;
  final String senderName;
  final bool isMe;
  final String text;
  final String timeLabel;
  final String? proposalTitle;
  final String? proposalSubtitle;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String? ?? '',
    senderName: json['senderName'] as String? ?? '',
    isMe: json['isMe'] as bool? ?? false,
    text: json['text'] as String? ?? '',
    timeLabel: json['timeLabel'] as String? ?? 'Vừa xong',
    proposalTitle: json['proposalTitle'] as String?,
    proposalSubtitle: json['proposalSubtitle'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'senderName': senderName,
    'isMe': isMe,
    'text': text,
    'timeLabel': timeLabel,
    'proposalTitle': proposalTitle,
    'proposalSubtitle': proposalSubtitle,
  };
}

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.title,
    required this.lastMessage,
    required this.timeLabel,
    required this.category, // Nhóm, Tin nhắn, Đặt chỗ, AI
    this.unreadCount = 0,
    this.isAi = false,
    this.tripId,
    this.memberNames = const [],
    required this.messages,
  });

  final String id;
  final String title;
  final String lastMessage;
  final String timeLabel;
  final String category;
  final int unreadCount;
  final bool isAi;

  /// Chuyến đi mà phòng chat này thuộc về (null = hội thoại thường/AI).
  final String? tripId;

  /// Tên thành viên trong phòng, chỉ có ở nhóm chat theo chuyến.
  final List<String> memberNames;
  final List<ChatMessage> messages;

  factory ChatConversation.fromJson(Map<String, dynamic> json) =>
      ChatConversation(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        lastMessage: json['lastMessage'] as String? ?? '',
        timeLabel: json['timeLabel'] as String? ?? '',
        category: json['category'] as String? ?? 'Tin nhắn',
        unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
        isAi: json['isAi'] as bool? ?? false,
        tripId: json['tripId'] as String?,
        memberNames: (json['memberNames'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        messages: (json['messages'] as List<dynamic>? ?? const [])
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  ChatConversation copyWith({
    String? lastMessage,
    String? timeLabel,
    int? unreadCount,
    List<ChatMessage>? messages,
  }) => ChatConversation(
    id: id,
    title: title,
    lastMessage: lastMessage ?? this.lastMessage,
    timeLabel: timeLabel ?? this.timeLabel,
    category: category,
    unreadCount: unreadCount ?? this.unreadCount,
    isAi: isAi,
    tripId: tripId,
    memberNames: memberNames,
    messages: messages ?? this.messages,
  );
}

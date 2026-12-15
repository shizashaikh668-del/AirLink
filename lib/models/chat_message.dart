import 'dart:convert';

class ChatMessage {
  final String id;
  final String threadId; // Peer's AirLink ID (e.g. Sajid125)
  final String threadName; // Peer's Display Name
  final String senderName;
  final String senderAirId;
  final String text;
  final DateTime timestamp;
  final bool isMe;
  String status; // 'pending' or 'sent'

  ChatMessage({
    required this.id,
    required this.threadId,
    required this.threadName,
    required this.senderName,
    required this.senderAirId,
    required this.text,
    required this.timestamp,
    required this.isMe,
    this.status = 'sent',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'threadId': threadId,
        'threadName': threadName,
        'senderName': senderName,
        'senderAirId': senderAirId,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'isMe': isMe,
        'status': status,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final fallbackSenderId = json['senderAirId'] as String? ?? 'PEER';
    final fallbackSenderName = json['senderName'] as String? ?? 'Offline Peer';
    return ChatMessage(
      id: json['id'] as String? ?? '',
      threadId: (json['threadId'] as String?)?.isNotEmpty == true
          ? json['threadId'] as String
          : fallbackSenderId,
      threadName: (json['threadName'] as String?)?.isNotEmpty == true
          ? json['threadName'] as String
          : fallbackSenderName,
      senderName: fallbackSenderName,
      senderAirId: fallbackSenderId,
      text: json['text'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      isMe: json['isMe'] as bool? ?? false,
      status: json['status'] as String? ?? 'sent',
    );
  }

  static String encodeList(List<ChatMessage> messages) =>
      jsonEncode(messages.map((m) => m.toJson()).toList());

  static List<ChatMessage> decodeList(String raw) {
    if (raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

class ChatThreadSummary {
  final String peerId;
  final String peerName;
  final String lastMessage;
  final DateTime lastTimestamp;
  final bool hasPending;
  final bool isLastFromMe;

  const ChatThreadSummary({
    required this.peerId,
    required this.peerName,
    required this.lastMessage,
    required this.lastTimestamp,
    required this.hasPending,
    required this.isLastFromMe,
  });
}
import 'package:nebula/models/attachment_model.dart';

/// Un message du chat. `role` vaut "user" ou "model" (convention Gemini).
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    DateTime? createdAt,
    this.isError = false,
    this.attachments = const [],
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String role;
  String content;
  final DateTime createdAt;
  bool isError;
  final List<Attachment> attachments;

  bool get isUser => role == 'user';

  factory ChatMessage.local(
    String role,
    String content, {
    List<Attachment> attachments = const [],
  }) =>
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        role: role,
        content: content,
        attachments: attachments,
      );

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
        id: map['id'].toString(),
        role: map['role'] as String,
        content: map['content'] as String,
        createdAt:
            DateTime.tryParse(map['created_at']?.toString() ?? '')?.toLocal(),
      );
}

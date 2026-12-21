/// Un message du chat. `role` vaut "user" ou "model" (convention Gemini).
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    DateTime? createdAt,
    this.isError = false,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String role;
  String content;
  final DateTime createdAt;
  bool isError;

  bool get isUser => role == 'user';

  factory ChatMessage.local(String role, String content) => ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        role: role,
        content: content,
      );

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
        id: map['id'].toString(),
        role: map['role'] as String,
        content: map['content'] as String,
        createdAt:
            DateTime.tryParse(map['created_at']?.toString() ?? '')?.toLocal(),
      );
}

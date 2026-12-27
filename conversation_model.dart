/// Une conversation sauvegardée dans Supabase.
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.projectId,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final String? projectId;

  factory Conversation.fromMap(Map<String, dynamic> map) => Conversation(
        id: map['id'].toString(),
        title: (map['title'] as String?) ?? 'Nouvelle conversation',
        updatedAt: DateTime.tryParse(map['updated_at']?.toString() ?? '')
                ?.toLocal() ??
            DateTime.now(),
        projectId: map['project_id']?.toString(),
      );
}

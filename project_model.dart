import 'package:nebula/models/conversation_model.dart';

/// Un projet : des conversations regroupées, avec des instructions communes.
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.instructions,
  });

  final String id;
  final String name;
  final String instructions;

  factory Project.fromMap(Map<String, dynamic> map) => Project(
        id: map['id'].toString(),
        name: (map['name'] as String?) ?? 'Projet',
        instructions: (map['instructions'] as String?) ?? '',
      );
}

/// Ce que l'écran des projets renvoie au chat.
class ProjectResult {
  const ProjectResult({required this.project, this.conversation, this.newChat = false});

  final Project project;
  final Conversation? conversation;
  final bool newChat;
}

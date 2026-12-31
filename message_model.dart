import 'package:nebula/core/action_tags.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/search_result_model.dart';

/// Une version d'une réponse (régénération ou comparaison de modèles).
class ReplyVersion {
  ReplyVersion({
    required this.content,
    this.thinking = '',
    this.steps = const [],
    this.sources = const [],
    this.attachments = const [],
    this.actions = const [],
    this.thinkSeconds,
    this.label,
  });

  final String content;
  final String thinking;
  final List<String> steps;
  final List<SearchResult> sources;
  final List<Attachment> attachments;
  final List<PhoneAction> actions;
  final int? thinkSeconds;

  /// Nom affiché dans le sélecteur (ex. le modèle utilisé).
  final String? label;

  factory ReplyVersion.from(ChatMessage m, {String? label}) => ReplyVersion(
        content: m.content,
        thinking: m.thinking,
        steps: m.steps,
        sources: m.sources,
        attachments: m.attachments,
        actions: m.actions,
        thinkSeconds: m.thinkSeconds,
        label: label,
      );

  void applyTo(ChatMessage m) {
    m.content = content;
    m.thinking = thinking;
    m.steps = steps;
    m.sources = sources;
    m.attachments = attachments;
    m.actions = actions;
    m.thinkSeconds = thinkSeconds;
  }
}

/// Un message du chat. `role` vaut "user" ou "model" (convention Gemini).
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    DateTime? createdAt,
    this.isError = false,
    this.attachments = const [],
    this.imagePath,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String role;
  String content;
  DateTime createdAt;
  bool isError;
  List<Attachment> attachments;

  /// Chemin de l'image créée dans le stockage Supabase (pour la retrouver plus tard).
  String? imagePath;

  /// Vrai tant que le message n'est pas parti (affiche « Envoi… »).
  bool pendingSend = false;

  /// Étape en cours (ex. « Recherche sur le web… »).
  String? status;

  /// Réflexion de l'IA (affichée dans la ligne dépliable au-dessus de la réponse).
  String thinking = '';
  bool thinkingOpen = false;
  DateTime? thinkStart;
  int? thinkSeconds;

  /// Étapes réalisées avant de répondre (ex. recherche web).
  List<String> steps = const [];

  /// Sources web utilisées pour cette réponse.
  List<SearchResult> sources = const [];

  /// Actions proposées sur le téléphone (alarme, minuteur, agenda).
  List<PhoneAction> actions = const [];

  /// Versions de la réponse (régénérations, comparaison de modèles).
  List<ReplyVersion> versions = [];
  int versionIndex = 0;

  /// Ex. « Mémoire mise à jour » quand un souvenir a été ajouté.
  String? memoryNote;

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
        imagePath: map['image_path']?.toString(),
      );
}

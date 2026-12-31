import 'dart:typed_data';

import 'package:nebula/core/app_config.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/models/project_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lecture / écriture des conversations dans Supabase.
/// Sans configuration Supabase ou sans session, tout est ignoré (mode local).
class ChatRepository {
  SupabaseClient get _db => Supabase.instance.client;

  bool get enabled =>
      AppConfig.hasSupabase && Supabase.instance.client.auth.currentUser != null;

  Future<List<Conversation>> listConversations() async {
    if (!enabled) return [];
    final rows = await _db
        .from('conversations')
        .select()
        .order('updated_at', ascending: false);
    return rows.map<Conversation>((r) => Conversation.fromMap(r)).toList();
  }

  Future<Conversation> createConversation(String title, {String? projectId}) async {
    final row = await _db
        .from('conversations')
        .insert({'title': title, if (projectId != null) 'project_id': projectId})
        .select()
        .single();
    return Conversation.fromMap(row);
  }

  Future<List<ChatMessage>> loadMessages(String conversationId) async {
    if (!enabled) return [];
    final rows = await _db
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);
    return rows.map<ChatMessage>((r) => ChatMessage.fromMap(r)).toList();
  }

  Future<DateTime?> addMessage(
    String conversationId,
    String role,
    String content, {
    String? imagePath,
  }) async {
    if (!enabled) return null;
    final row = await _db
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'role': role,
          'content': content,
          if (imagePath != null) 'image_path': imagePath,
        })
        .select('created_at')
        .single();
    await _db
        .from('conversations')
        .update({'updated_at': DateTime.now().toUtc().toIso8601String()}).eq(
            'id', conversationId);
    return DateTime.tryParse(row['created_at'].toString())?.toLocal();
  }

  /// Supprime ce message et tous ceux qui suivent (utilisé pour « Modifier »).
  Future<void> deleteFrom(String conversationId, DateTime from) async {
    if (!enabled) return;
    await _db
        .from('messages')
        .delete()
        .eq('conversation_id', conversationId)
        .gte('created_at', from.toUtc().toIso8601String());
  }

  Future<void> deleteConversation(String id) async {
    if (!enabled) return;
    await _db.from('conversations').delete().eq('id', id);
  }

  Future<void> renameConversation(String id, String title) async {
    if (!enabled) return;
    await _db.from('conversations').update({'title': title}).eq('id', id);
  }

  /// Supprime la dernière réponse de Ulysse (utilisé par « Régénérer »).
  Future<void> deleteLastModelMessage(String conversationId) async {
    if (!enabled) return;
    final rows = await _db
        .from('messages')
        .select('id')
        .eq('conversation_id', conversationId)
        .eq('role', 'model')
        .order('created_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return;
    await _db.from('messages').delete().eq('id', rows.first['id']);
  }

  Future<void> deleteAllConversations() async {
    if (!enabled) return;
    final uid = _db.auth.currentUser!.id;
    await _db.from('conversations').delete().eq('user_id', uid);
  }

  // ------------------------------------------------------------------ projets

  Future<List<Project>> listProjects() async {
    if (!enabled) return [];
    final rows = await _db
        .from('projects')
        .select()
        .order('updated_at', ascending: false);
    return rows.map<Project>((r) => Project.fromMap(r)).toList();
  }

  Future<Project?> getProject(String id) async {
    if (!enabled) return null;
    final row = await _db.from('projects').select().eq('id', id).maybeSingle();
    return row == null ? null : Project.fromMap(row);
  }

  Future<Project> createProject(String name, String instructions) async {
    final row = await _db
        .from('projects')
        .insert({'name': name, 'instructions': instructions})
        .select()
        .single();
    return Project.fromMap(row);
  }

  Future<void> updateProject(String id, String name, String instructions) async {
    await _db.from('projects').update({
      'name': name,
      'instructions': instructions,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> deleteProject(String id) async {
    await _db.from('projects').delete().eq('id', id);
  }

  Future<List<Conversation>> listConversationsOfProject(String projectId) async {
    if (!enabled) return [];
    final rows = await _db
        .from('conversations')
        .select()
        .eq('project_id', projectId)
        .order('updated_at', ascending: false);
    return rows.map<Conversation>((r) => Conversation.fromMap(r)).toList();
  }

  // ------------------------------------------------------------------- images

  /// Envoie une image créée dans le stockage privé et renvoie son chemin.
  Future<String> uploadImage(Uint8List bytes) async {
    final uid = _db.auth.currentUser!.id;
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage.from('images').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return path;
  }

  Future<Uint8List> downloadImage(String path) =>
      _db.storage.from('images').download(path);

  /// Messages qui contiennent une image créée (les plus récents d'abord).
  Future<List<Map<String, dynamic>>> listImageMessages() async {
    if (!enabled) return [];
    final rows = await _db
        .from('messages')
        .select('id, content, image_path, created_at')
        .not('image_path', 'is', null)
        .order('created_at', ascending: false)
        .limit(200);
    return rows;
  }

  Future<void> removeImage(String messageId, String path) async {
    await _db.storage.from('images').remove([path]);
    try {
      await _db.from('messages').update({'image_path': null}).eq('id', messageId);
    } catch (_) {}
  }
}

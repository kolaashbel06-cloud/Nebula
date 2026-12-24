import 'package:nebula/core/app_config.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/models/message_model.dart';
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

  Future<Conversation> createConversation(String title) async {
    final row =
        await _db.from('conversations').insert({'title': title}).select().single();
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
      String conversationId, String role, String content) async {
    if (!enabled) return null;
    final row = await _db
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'role': role,
          'content': content,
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
}

import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/screens/settings_screen.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/services/gemini_service.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/history_drawer.dart';
import 'package:nebula/widgets/message_bubble.dart';
import 'package:nebula/widgets/nebula_background.dart';
import 'package:nebula/widgets/pill_text_field.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _gemini = GeminiService();
  final _repo = ChatRepository();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];

  List<Conversation> _conversations = [];
  String? _conversationId;
  bool _sending = false;
  bool _loadingConversation = false;

  @override
  void initState() {
    super.initState();
    _loadModel();
    _refreshHistory();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadModel() async {
    final saved = await SettingsService.getModel();
    _gemini.model =
        (saved != null && saved.trim().isNotEmpty) ? saved : AppConfig.geminiModel;
  }

  Future<void> _refreshHistory() async {
    try {
      final list = await _repo.listConversations();
      if (!mounted) return;
      setState(() => _conversations = list);
    } catch (_) {
      // L'historique est optionnel : on ignore les erreurs réseau.
    }
  }

  Future<void> _persist(Future<void> Function() job) async {
    try {
      await job();
    } catch (_) {
      // La sauvegarde ne doit jamais bloquer la conversation.
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _scrollToEnd({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (jump) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(end,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  String _titleFrom(String text) {
    final one = text.replaceAll('\n', ' ').trim();
    return one.length > 40 ? '${one.substring(0, 40)}…' : one;
  }

  void _newChat() {
    if (_sending) return;
    setState(() {
      _messages.clear();
      _conversationId = null;
    });
  }

  Future<void> _openConversation(Conversation c) async {
    if (_sending) return;
    setState(() {
      _loadingConversation = true;
      _conversationId = c.id;
      _messages.clear();
    });
    try {
      final loaded = await _repo.loadMessages(c.id);
      if (!mounted) return;
      setState(() => _messages.addAll(loaded));
      _scrollToEnd(jump: true);
    } catch (_) {
      _toast('Impossible de charger cette conversation.');
    } finally {
      if (mounted) setState(() => _loadingConversation = false);
    }
  }

  Future<void> _deleteConversation(Conversation c) async {
    await _persist(() => _repo.deleteConversation(c.id));
    if (_conversationId == c.id) _newChat();
    await _refreshHistory();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    await _loadModel();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();

    final userMsg = ChatMessage.local('user', text);
    final botMsg = ChatMessage.local('model', '');
    setState(() {
      _messages
        ..add(userMsg)
        ..add(botMsg);
      _sending = true;
    });
    _scrollToEnd();

    // 1) Sauvegarde du message de l'utilisateur
    await _persist(() async {
      if (_repo.enabled && _conversationId == null) {
        final c = await _repo.createConversation(_titleFrom(text));
        _conversationId = c.id;
      }
      final id = _conversationId;
      if (id != null) await _repo.addMessage(id, 'user', text);
    });

    // 2) Réponse de Gemini en streaming
    try {
      final history = _messages
          .where((m) => !m.isError && m.content.trim().isNotEmpty)
          .toList();
      final buffer = StringBuffer();
      await for (final chunk in _gemini.streamReply(history)) {
        buffer.write(chunk);
        if (!mounted) return;
        setState(() => botMsg.content = buffer.toString());
        _scrollToEnd(jump: true);
      }
      if (buffer.isEmpty) {
        throw GeminiException(
            "Nébula n'a rien répondu (réponse filtrée ?). Reformule ta question.");
      }
      await _persist(() async {
        final id = _conversationId;
        if (id != null) await _repo.addMessage(id, 'model', buffer.toString());
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        botMsg.content =
            e is GeminiException ? e.message : 'Erreur inattendue : $e';
        botMsg.isError = true;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
      _refreshHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return NebulaBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        drawer: HistoryDrawer(
          conversations: _conversations,
          currentId: _conversationId,
          persistent: _repo.enabled,
          onSelect: _openConversation,
          onNew: _newChat,
          onDelete: _deleteConversation,
          onSettings: _openSettings,
        ),
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.asset('assets/icon/icon.png', width: 28, height: 28),
              ),
              const SizedBox(width: 10),
              const Text('Nébula'),
            ],
          ),
          actions: [
            IconButton(
              tooltip: AppStrings.newChat,
              icon: const Icon(Icons.add_comment_outlined),
              onPressed: _sending ? null : _newChat,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(child: _buildBody()),
              _buildInputBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadingConversation) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_messages.isEmpty) return _buildWelcome();
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      itemCount: _messages.length,
      itemBuilder: (context, i) => MessageBubble(message: _messages[i]),
    );
  }

  Widget _buildWelcome() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                boxShadow: [
                  BoxShadow(color: NebulaColors.lilacA(0.4), blurRadius: 50),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(34),
                child:
                    Image.asset('assets/icon/icon.png', width: 112, height: 112),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              AppStrings.welcomeTitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.welcomeSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: NebulaColors.lilacA(0.75)),
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in AppStrings.suggestions)
                  ActionChip(
                    label: Text(s),
                    shape: StadiumBorder(
                      side: BorderSide(color: NebulaColors.lilacA(0.35)),
                    ),
                    backgroundColor: NebulaColors.lilacA(0.08),
                    labelStyle: const TextStyle(color: NebulaColors.text),
                    onPressed: () => _send(s),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: PillTextField(
              controller: _controller,
              hint: AppStrings.inputHint,
              minLines: 1,
              maxLines: 5,
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: NebulaColors.lilac,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _sending ? null : _send,
              child: SizedBox(
                width: 54,
                height: 54,
                child: _sending
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: NebulaColors.indigo,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded,
                        color: NebulaColors.indigo),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/screens/settings_screen.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/services/llm_service.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/history_drawer.dart';
import 'package:nebula/widgets/message_bubble.dart';
import 'package:nebula/widgets/nebula_background.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:speech_to_text/speech_to_text.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _llm = LlmService();
  final _repo = ChatRepository();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  final List<Attachment> _pending = [];
  final SpeechToText _stt = SpeechToText();

  List<Conversation> _conversations = [];
  String? _conversationId;
  bool _sending = false;
  bool _loadingConversation = false;
  bool _sttReady = false;
  bool _listening = false;
  String? _sttLocale;
  String _textBeforeListening = '';

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _refreshHistory();
  }

  @override
  void dispose() {
    _stt.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    _llm.apiKey = (await SettingsService.getApiKey()) ?? AppConfig.llmApiKey;
    _llm.baseUrl = (await SettingsService.getBaseUrl()) ?? AppConfig.llmBaseUrl;
    _llm.model = (await SettingsService.getModel()) ?? AppConfig.llmModel;
    _llm.visionModel =
        (await SettingsService.getVisionModel()) ?? AppConfig.llmVisionModel;
    if (mounted) setState(() {});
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
    await _loadSettings();
  }

  Future<void> _pickFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: true,
        type: FileType.custom,
        allowedExtensions: Attachment.supportedExtensions,
      );
      if (result == null) return;
      for (final f in result.files) {
        final bytes = f.bytes;
        final mime = Attachment.mimeFromExtension(f.extension);
        if (bytes == null || mime == null) {
          _toast('Fichier non pris en charge : ${f.name}');
          continue;
        }
        if (bytes.length > 10 * 1024 * 1024) {
          _toast('${f.name} dépasse 10 Mo.');
          continue;
        }
        final total =
            _pending.fold<int>(0, (sum, a) => sum + a.bytes.length) + bytes.length;
        if (_pending.length >= 5 || total > 15 * 1024 * 1024) {
          _toast('Trop de fichiers : 5 maximum, 15 Mo au total.');
          break;
        }
        _pending.add(Attachment(name: f.name, mimeType: mime, bytes: bytes));
      }
      if (mounted) setState(() {});
    } catch (_) {
      _toast("Impossible d'ouvrir le sélecteur de fichiers.");
    }
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      await _stt.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!_sttReady) {
      _sttReady = await _stt.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _listening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (!_sttReady) {
        _toast('Micro indisponible. Autorise le micro dans les réglages du téléphone.');
        return;
      }
      final locales = await _stt.locales();
      final fr = locales
          .where((l) => l.localeId.toLowerCase().startsWith('fr'))
          .toList();
      _sttLocale = fr.isNotEmpty ? fr.first.localeId : null;
    }
    _textBeforeListening = _controller.text.trim();
    if (mounted) setState(() => _listening = true);
    await _stt.listen(
      localeId: _sttLocale,
      listenFor: const Duration(minutes: 2),
      pauseFor: const Duration(seconds: 6),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
      onResult: (result) {
        final words = result.recognizedWords;
        final base = _textBeforeListening;
        _controller.text = base.isEmpty ? words : '$base $words';
        _controller.selection =
            TextSelection.collapsed(offset: _controller.text.length);
      },
    );
  }

  IconData _iconFor(Attachment a) {
    if (a.isImage) return Icons.image_outlined;
    if (a.isPdf) return Icons.picture_as_pdf_outlined;
    if (a.isAudio) return Icons.audiotrack_outlined;
    return Icons.insert_drive_file_outlined;
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    final atts = preset == null ? List<Attachment>.of(_pending) : <Attachment>[];
    if ((text.isEmpty && atts.isEmpty) || _sending) return;
    if (_listening) {
      await _stt.stop();
      _listening = false;
    }
    _controller.clear();
    _pending.clear();

    final userMsg = ChatMessage.local('user', text, attachments: atts);
    final botMsg = ChatMessage.local('model', '');
    setState(() {
      _messages
        ..add(userMsg)
        ..add(botMsg);
      _sending = true;
    });
    _scrollToEnd();

    // 1) Sauvegarde du message de l'utilisateur (le texte et le nom des fichiers)
    final saved = [
      if (text.isNotEmpty) text,
      for (final a in atts) '📎 ${a.name}',
    ].join('\n');
    await _persist(() async {
      if (_repo.enabled && _conversationId == null) {
        final c = await _repo.createConversation(_titleFrom(saved));
        _conversationId = c.id;
      }
      final id = _conversationId;
      if (id != null) await _repo.addMessage(id, 'user', saved);
    });

    // 2) Réponse de Gemini en streaming
    try {
      final history = _messages
          .where((m) =>
              !m.isError &&
              (m.content.trim().isNotEmpty || m.attachments.isNotEmpty))
          .toList();
      final buffer = StringBuffer();
      await for (final chunk in _llm.streamReply(history)) {
        buffer.write(chunk);
        if (!mounted) return;
        setState(() => botMsg.content = buffer.toString());
        _scrollToEnd(jump: true);
      }
      if (buffer.isEmpty) {
        throw LlmException(
            "Nébula n'a rien répondu. Reformule ta question.");
      }
      await _persist(() async {
        final id = _conversationId;
        if (id != null) await _repo.addMessage(id, 'model', buffer.toString());
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        botMsg.content =
            e is LlmException ? e.message : 'Erreur inattendue : $e';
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
                child: Image.asset('assets/icon/icon.png', width: 30, height: 30),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Nébula', style: TextStyle(height: 1.1)),
                  Padding(
                    padding: const EdgeInsets.only(left: 34),
                    child: Text(
                      'by belop',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.1,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w500,
                        color: NebulaColors.lilacA(0.85),
                      ),
                    ),
                  ),
                ],
              ),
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
            if (_llm.needsKey) ...[
              const SizedBox(height: 28),
              NebulaButton(
                label: 'Ajouter ma clé API',
                icon: Icons.key_rounded,
                onPressed: _openSettings,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pendingPill(int index) {
    final a = _pending[index];
    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: NebulaColors.lilacA(0.12),
        borderRadius: BorderRadius.circular(AppTheme.pillRadius),
        border: Border.all(color: NebulaColors.lilacA(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_iconFor(a), size: 16, color: NebulaColors.lilac),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              a.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: 'Retirer',
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => setState(() => _pending.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_pending.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pending.length,
                  separatorBuilder: (context, i) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => _pendingPill(i),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: PillTextField(
                  controller: _controller,
                  hint: _listening ? "Je t'écoute…" : AppStrings.inputHint,
                  minLines: 1,
                  maxLines: 5,
                  prefix: IconButton(
                    tooltip: 'Joindre un fichier',
                    color: NebulaColors.lilacA(0.85),
                    icon: const Icon(Icons.attach_file_rounded),
                    onPressed: _sending ? null : _pickFiles,
                  ),
                  suffix: IconButton(
                    tooltip: _listening ? 'Arrêter' : 'Parler',
                    color: _listening
                        ? NebulaColors.lilac
                        : NebulaColors.lilacA(0.85),
                    icon: Icon(_listening
                        ? Icons.stop_circle_rounded
                        : Icons.mic_none_rounded),
                    onPressed: _sending ? null : _toggleListening,
                  ),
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
        ],
      ),
    );
  }
}

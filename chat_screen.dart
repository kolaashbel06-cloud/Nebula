import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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
import 'package:nebula/widgets/model_picker_sheet.dart';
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
  final _stt = SpeechToText();
  final _imagePicker = ImagePicker();
  final List<ChatMessage> _messages = [];
  final List<Attachment> _pending = [];

  List<Conversation> _conversations = [];
  String? _conversationId;
  bool _sending = false;
  bool _stopRequested = false;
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

  // ---------------------------------------------------------------- réglages

  Future<void> _loadSettings() async {
    _llm.apiKey = (await SettingsService.getApiKey()) ?? AppConfig.llmApiKey;
    _llm.baseUrl = (await SettingsService.getBaseUrl()) ?? AppConfig.llmBaseUrl;
    _llm.model = (await SettingsService.getModel()) ?? AppConfig.llmModel;
    _llm.visionModel =
        (await SettingsService.getVisionModel()) ?? AppConfig.llmVisionModel;
    if (mounted) setState(() {});
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    await _loadSettings();
  }

  String get _modelLabel {
    final m = _llm.model;
    if (m == 'openrouter/free') return 'Auto gratuit';
    final s = m.split('/').last.replaceAll(':free', '');
    return s.length > 16 ? '${s.substring(0, 16)}…' : s;
  }

  Future<void> _pickModel() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ModelPickerSheet(service: _llm),
    );
    if (chosen == null) return;
    _llm.model = chosen;
    await SettingsService.setModel(chosen);
    if (mounted) setState(() {});
  }

  // -------------------------------------------------------------- historique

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
      _pending.clear();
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

  Future<void> _renameConversation(Conversation c) async {
    final ctrl = TextEditingController(text: c.title);
    final p = AppPalette.of(context);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Renommer'),
        content: PillTextField(controller: ctrl, hint: 'Titre', autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (title == null || title.isEmpty) return;
    await _persist(() => _repo.renameConversation(c.id, title));
    await _refreshHistory();
  }

  // ---------------------------------------------------------- pièces jointes

  bool _addAttachment(String name, Uint8List? bytes, String? mime) {
    if (bytes == null || mime == null) {
      _toast('Fichier non pris en charge : $name');
      return true;
    }
    if (bytes.length > 10 * 1024 * 1024) {
      _toast('$name dépasse 10 Mo.');
      return true;
    }
    final total =
        _pending.fold<int>(0, (sum, a) => sum + a.bytes.length) + bytes.length;
    if (_pending.length >= 5 || total > 15 * 1024 * 1024) {
      _toast('Trop de fichiers : 5 maximum, 15 Mo au total.');
      return false;
    }
    _pending.add(Attachment(name: name, mimeType: mime, bytes: bytes));
    return true;
  }

  Future<void> _pickFiles({bool imagesOnly = false}) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: true,
        type: imagesOnly ? FileType.image : FileType.custom,
        allowedExtensions: imagesOnly ? null : Attachment.supportedExtensions,
      );
      if (result == null) return;
      for (final f in result.files) {
        final mime = Attachment.mimeFromExtension(f.extension);
        if (!_addAttachment(f.name, f.bytes, mime)) break;
      }
      if (mounted) setState(() {});
    } catch (_) {
      _toast("Impossible d'ouvrir le sélecteur de fichiers.");
    }
  }

  Future<void> _takePhoto() async {
    try {
      final shot = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (shot == null) return;
      final bytes = await shot.readAsBytes();
      _addAttachment(
        'photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
        bytes,
        'image/jpeg',
      );
      if (mounted) setState(() {});
    } catch (_) {
      _toast("Impossible d'ouvrir l'appareil photo.");
    }
  }

  Future<void> _showAddMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _menuTile(ctx, Icons.photo_camera_outlined, 'Prendre une photo', 'camera'),
            _menuTile(ctx, Icons.image_outlined, 'Ajouter des photos', 'photos'),
            _menuTile(ctx, Icons.attach_file_rounded, 'Ajouter des fichiers', 'files'),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    switch (choice) {
      case 'camera':
        await _takePhoto();
      case 'photos':
        await _pickFiles(imagesOnly: true);
      case 'files':
        await _pickFiles();
    }
  }

  Widget _menuTile(BuildContext ctx, IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => Navigator.pop(ctx, value),
    );
  }

  // --------------------------------------------------------------- dictée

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

  // ----------------------------------------------------------------- envoi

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
    setState(() => _messages.add(userMsg));
    _scrollToEnd();

    // Sauvegarde du message de l'utilisateur (texte + nom des fichiers)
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

    await _generate();
  }

  Future<void> _regenerate() async {
    if (_sending || _messages.isEmpty || _messages.last.isUser) return;
    final removed = _messages.last;
    setState(() => _messages.removeLast());
    if (!removed.isError) {
      await _persist(() async {
        final id = _conversationId;
        if (id != null) await _repo.deleteLastModelMessage(id);
      });
    }
    await _generate();
  }

  Future<void> _generate() async {
    final botMsg = ChatMessage.local('model', '');
    setState(() {
      _messages.add(botMsg);
      _sending = true;
      _stopRequested = false;
    });
    _scrollToEnd();

    try {
      final history = _messages
          .where((m) =>
              m != botMsg &&
              !m.isError &&
              (m.content.trim().isNotEmpty || m.attachments.isNotEmpty))
          .toList();
      final buffer = StringBuffer();
      await for (final chunk in _llm.streamReply(history)) {
        buffer.write(chunk);
        if (!mounted) return;
        setState(() => botMsg.content = buffer.toString());
        _scrollToEnd(jump: true);
        if (_stopRequested) break;
      }
      if (buffer.isEmpty) {
        if (_stopRequested) {
          if (mounted) setState(() => _messages.remove(botMsg));
          return;
        }
        throw LlmException("Nébula n'a rien répondu. Reformule ta question.");
      }
      await _persist(() async {
        final id = _conversationId;
        if (id != null) await _repo.addMessage(id, 'model', buffer.toString());
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        botMsg.content = e is LlmException ? e.message : 'Erreur inattendue : $e';
        botMsg.isError = true;
      });
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _stopRequested = false;
        });
      }
      _refreshHistory();
    }
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      drawer: HistoryDrawer(
        conversations: _conversations,
        currentId: _conversationId,
        persistent: _repo.enabled,
        onSelect: _openConversation,
        onNew: _newChat,
        onDelete: _deleteConversation,
        onRename: _renameConversation,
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
                      color: p.muted,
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
            Expanded(child: _buildBody(p)),
            _buildComposer(p),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(AppPalette p) {
    if (_loadingConversation) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_messages.isEmpty) return _buildWelcome(p);
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        final last = i == _messages.length - 1;
        return MessageBubble(
          message: m,
          streaming: _sending && last && !m.isUser,
          onRegenerate: (!_sending && last && !m.isUser) ? _regenerate : null,
        );
      },
    );
  }

  Widget _buildWelcome(AppPalette p) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Image.asset('assets/icon/icon.png', width: 96, height: 96),
            ),
            const SizedBox(height: 24),
            Text(
              AppStrings.welcomeTitle,
              textAlign: TextAlign.center,
              style: AppFonts.content(context, size: 26, height: 1.25),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.welcomeSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted),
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
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                    backgroundColor: p.surface,
                    labelStyle: TextStyle(color: p.text),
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

  Widget _circle(
    AppPalette p, {
    required IconData icon,
    required VoidCallback? onTap,
    bool filled = false,
    String? tooltip,
  }) {
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Tooltip(
        message: tooltip ?? '',
        child: Material(
          color: filled ? p.accent : Colors.transparent,
          shape: CircleBorder(
            side: filled ? BorderSide.none : BorderSide(color: p.border),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 20, color: filled ? p.onAccent : p.text),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pendingPill(AppPalette p, int index) {
    final a = _pending[index];
    final icon = a.isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined;
    return Container(
      height: 38,
      padding: const EdgeInsets.only(left: 12, right: 2),
      decoration: BoxDecoration(
        color: p.surfaceHigh,
        borderRadius: BorderRadius.circular(AppTheme.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: p.muted),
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

  Widget _buildComposer(AppPalette p) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: p.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_pending.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pending.length,
                  separatorBuilder: (context, i) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => _pendingPill(p, i),
                ),
              ),
            ),
          TextField(
            controller: _controller,
            minLines: 1,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            style: AppFonts.content(context, size: 16.5, height: 1.35),
            decoration: InputDecoration(
              hintText: _listening ? "Je t'écoute…" : AppStrings.inputHint,
              hintStyle: TextStyle(color: p.muted),
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _circle(p,
                  icon: Icons.add_rounded,
                  tooltip: 'Joindre',
                  onTap: _sending ? null : _showAddMenu),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                onTap: _sending ? null : _pickModel,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.only(left: 14, right: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_modelLabel, style: const TextStyle(fontSize: 14)),
                      Icon(Icons.expand_more_rounded, size: 18, color: p.muted),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              _circle(
                p,
                icon: _listening ? Icons.stop_rounded : Icons.mic_none_rounded,
                filled: _listening,
                tooltip: _listening ? 'Arrêter' : 'Parler',
                onTap: _sending ? null : _toggleListening,
              ),
              const SizedBox(width: 8),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  if (_sending) {
                    return _circle(
                      p,
                      icon: Icons.stop_rounded,
                      filled: true,
                      tooltip: 'Arrêter',
                      onTap: () => setState(() => _stopRequested = true),
                    );
                  }
                  final canSend =
                      _controller.text.trim().isNotEmpty || _pending.isNotEmpty;
                  return _circle(
                    p,
                    icon: Icons.arrow_upward_rounded,
                    filled: true,
                    tooltip: 'Envoyer',
                    onTap: canSend ? _send : null,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

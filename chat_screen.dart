import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nebula/core/action_tags.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_state.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/greetings.dart';
import 'package:nebula/core/personas.dart';
import 'package:nebula/core/reply_parser.dart';
import 'package:nebula/core/speech_text.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/models/project_model.dart';
import 'package:nebula/models/search_result_model.dart';
import 'package:nebula/screens/conversations_screen.dart';
import 'package:nebula/screens/gallery_screen.dart';
import 'package:nebula/screens/key_setup_screen.dart';
import 'package:nebula/screens/projects_screen.dart';
import 'package:nebula/screens/retrospective_screen.dart';
import 'package:nebula/screens/settings_screen.dart';
import 'package:nebula/services/auth_service.dart';
import 'package:nebula/services/audio_service.dart';
import 'package:nebula/services/background_service.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/services/image_gen_service.dart';
import 'package:nebula/services/llm_service.dart';
import 'package:nebula/services/memory_service.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/services/web_search_service.dart';
import 'package:nebula/widgets/attachment_tile.dart';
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

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _llm = LlmService();
  final _search = WebSearchService();
  final _memory = MemoryService();
  final _imageGen = ImageGenService();
  final _audio = AudioService();
  final _focus = FocusNode();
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
  bool _webSearch = false;
  bool _saveHistory = true;
  bool _memoryOn = true;
  bool _imageMode = false;
  bool _voiceMode = false;
  bool _autoTitle = true;
  bool _needsTitle = false;
  ChatMessage? _speaking;
  Project? _project;
  Persona? _persona;
  String? _compareModel;
  String? _imageContext;
  ChatMessage? _editing;
  String _greeting = '';
  bool _background = true;
  bool _askedNotif = false;
  bool _retryOnResume = false;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  bool _showJump = false;
  double _lastSpacer = 0;
  bool _autoSend = false;
  String _sttLang = 'auto';
  String _initial = 'N';
  List<LocaleName> _sttLocales = [];

  // Message épinglé en haut après l'envoi (comme Claude) + mesures pour l'espace libre
  ChatMessage? _pinnedUser;
  ChatMessage? _pinnedBot;
  final GlobalKey _userKey = GlobalKey();
  final GlobalKey _botKey = GlobalKey();
  double _userH = 0;
  double _botH = 0;

  StreamSubscription<String>? _sub;
  Completer<void>? _done;
  bool _sttReady = false;
  bool _listening = false;
  String _textBeforeListening = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BackgroundService.ensureHandler();
    BackgroundService.onSpeechDone = _onSpeechDone;
    _scroll.addListener(_onScroll);
    _loadSettings().then((_) => _checkIncoming());
    BackgroundService.onIncoming = _handleIncoming;
    _refreshHistory();
  }

  @override
  void dispose() {
    BackgroundService.onSpeechDone = null;
    BackgroundService.onIncoming = null;
    BackgroundService.stopSpeaking();
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _stt.cancel();
    _controller.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- réglages

  Future<void> _loadSettings() async {
    await _llm.loadFromSettings();
    _memoryOn = _llm.memoryEnabled;
    await _imageGen.loadFromSettings();
    await _audio.loadFromSettings();
    if (_greeting.isEmpty) _greeting = Greetings.pick(_llm.nickname);
    _background = await SettingsService.getBackground();
    _autoTitle = await SettingsService.getAutoTitle();
    _search.tavilyKey = (await SettingsService.getTavilyKey()) ?? '';
    _webSearch = await SettingsService.getWebSearch();
    _saveHistory = await SettingsService.getSaveHistory();
    _autoSend = await SettingsService.getSttAutoSend();
    _sttLang = await SettingsService.getSttLang();
    final source = _llm.nickname.trim().isNotEmpty
        ? _llm.nickname.trim()
        : (AppConfig.hasSupabase ? AuthService().currentUser?.email ?? '' : '');
    _initial = source.isEmpty ? 'N' : source.substring(0, 1).toUpperCase();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state == AppLifecycleState.resumed && _retryOnResume) {
      _retryOnResume = false;
      if (!_sending &&
          _messages.isNotEmpty &&
          !_messages.last.isUser &&
          _messages.last.isError) {
        _regenerate();
      }
    }
  }

  String _preview(String s) {
    final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length > 140 ? '${t.substring(0, 140)}…' : t;
  }

  Future<int> _saveFacts(List<String> facts) async {
    try {
      final n = await _memory.addAll(facts);
      if (n > 0) _llm.memory = await _memory.promptBlock();
      return n;
    } catch (_) {
      return 0;
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final far = _scroll.position.maxScrollExtent -
            _scroll.position.pixels -
            _lastSpacer >
        240;
    if (far != _showJump) setState(() => _showJump = far);
  }

  void _jumpToEnd() {
    if (!_scroll.hasClients) return;
    final target = math.max(0.0, _scroll.position.maxScrollExtent - _lastSpacer);
    _scroll.animateTo(target,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Widget _jumpButton(AppPalette p) {
    return Material(
      color: p.surfaceHigh,
      elevation: 2,
      shape: CircleBorder(side: BorderSide(color: p.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _jumpToEnd,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(Icons.arrow_downward_rounded, size: 20, color: p.text),
        ),
      ),
    );
  }

  Future<Project?> _projectFor(String? id) async {
    if (id == null) return null;
    try {
      return await _repo.getProject(id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _restoreImage(ChatMessage m) async {
    try {
      final bytes = await _repo.downloadImage(m.imagePath!);
      if (!mounted) return;
      setState(() => m.attachments = [
            Attachment(name: 'image.jpg', mimeType: 'image/jpeg', bytes: bytes),
          ]);
    } catch (_) {}
  }

  void _openGallery() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GalleryScreen()));
  }

  Future<void> _openKeySetup() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const KeySetupScreen()),
    );
    if (ok == true) await _loadSettings();
  }

  Future<void> _pickPersona() async {
    final p = AppPalette.of(context);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final ps in Personas.all)
                ListTile(
                  leading: Icon(ps.icon),
                  title: Text(ps.name),
                  trailing: _persona?.id == ps.id ? Icon(Icons.check_rounded, color: p.text) : null,
                  onTap: () => Navigator.pop(ctx, ps.id),
                ),
              if (_persona != null)
                ListTile(
                  leading: const Icon(Icons.close_rounded),
                  title: const Text('Aucune personnalité'),
                  onTap: () => Navigator.pop(ctx, ''),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => _persona =
        chosen.isEmpty ? null : Personas.all.firstWhere((x) => x.id == chosen));
  }

  Future<void> _pickCompare() async {
    if (_compareModel != null) {
      setState(() => _compareModel = null);
      return;
    }
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ModelPickerSheet(service: _llm),
    );
    if (chosen != null && mounted) setState(() => _compareModel = chosen);
  }

  String _shortModel(String m) {
    if (m == 'openrouter/free') return 'Auto gratuit';
    final s = m.split('/').last.replaceAll(':free', '');
    return s.length > 16 ? '${s.substring(0, 16)}…' : s;
  }

  Future<void> _runAction(PhoneAction a) async {
    final ok = await BackgroundService.phoneAction(a.toChannel());
    if (!mounted) return;
    if (ok) {
      setState(() => a.done = true);
    } else {
      _toast("Impossible d'ouvrir l'application correspondante.");
    }
  }

  void _switchVersion(ChatMessage m, int delta) {
    final i = (m.versionIndex + delta).clamp(0, m.versions.length - 1).toInt();
    if (i == m.versionIndex) return;
    setState(() {
      m.versionIndex = i;
      m.versions[i].applyTo(m);
    });
  }

  Future<void> _runCompare(
    ChatMessage bot,
    List<ChatMessage> history,
    String model,
    String? webContext,
  ) async {
    _toast('Comparaison avec ${_shortModel(model)}…');
    try {
      final b = StringBuffer();
      await for (final c in _llm.streamReply(
        history,
        webContext: webContext,
        modelOverride: model,
      )) {
        b.write(c);
      }
      final parsed = ReplyParser.parse(b.toString());
      final text = ActionTags.clean(MemoryTags.clean(parsed.answer)).trim();
      if (text.isEmpty) {
        _toast("Le second modèle n'a rien répondu.");
        return;
      }
      final a = ReplyVersion.from(bot, label: _shortModel(_llm.model));
      final v = ReplyVersion(content: text, thinking: parsed.thinking, label: _shortModel(model));
      if (mounted) {
        setState(() {
          bot.versions = [a, v];
          bot.versionIndex = 0;
        });
      }
    } catch (e) {
      _toast(e is LlmException ? e.message : 'Comparaison impossible.');
    }
  }

  Future<void> _openProjects() async {
    final r = await Navigator.of(context).push<ProjectResult>(
      MaterialPageRoute<ProjectResult>(builder: (_) => const ProjectsScreen()),
    );
    if (r == null || !mounted) return;
    if (r.conversation != null) {
      await _openConversation(r.conversation!, project: r.project);
    } else if (r.newChat) {
      _newChat();
      setState(() => _project = r.project);
    }
  }

  Future<void> _export(Conversation c) async {
    try {
      final msgs = c.id == _conversationId ? _messages : await _repo.loadMessages(c.id);
      final b = StringBuffer('# ${c.title}\n\n');
      for (final m in msgs) {
        if (m.isError) continue;
        b.writeln('**${m.isUser ? 'Moi' : AppStrings.appName} :** ${m.content}\n');
      }
      await BackgroundService.share(b.toString());
    } catch (_) {
      _toast("Impossible d'exporter cette conversation.");
    }
  }

  // -------------------------------------------------------------------- voix

  void _onSpeechDone() {
    if (!mounted) return;
    setState(() => _speaking = null);
    if (_voiceMode && !_sending && !_listening) _toggleListening();
  }

  void _speak(ChatMessage m) {
    if (identical(_speaking, m)) {
      BackgroundService.stopSpeaking();
      setState(() => _speaking = null);
      return;
    }
    final txt = SpeechText.clean(m.content);
    if (txt.isEmpty) return;
    BackgroundService.speak(txt);
    setState(() => _speaking = m);
  }

  Future<void> _toggleVoiceMode() async {
    if (_voiceMode) {
      setState(() => _voiceMode = false);
      if (_listening) {
        await _stt.stop();
        if (mounted) setState(() => _listening = false);
      }
      BackgroundService.stopSpeaking();
      if (mounted) setState(() => _speaking = null);
      return;
    }
    setState(() => _voiceMode = true);
    if (!_listening && !_sending) await _toggleListening();
  }

  Future<void> _editImage(String caption, String modification) async {
    if (_sending) return;
    _imageContext = caption;
    _imageMode = true;
    await _send(modification);
  }

  Future<void> _openConversations() async {
    final chosen = await Navigator.of(context).push<Conversation>(
      MaterialPageRoute<Conversation>(builder: (_) => const ConversationsScreen()),
    );
    await _refreshHistory();
    if (chosen != null) await _openConversation(chosen);
  }

  void _openRetrospective() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RetrospectiveScreen()),
    );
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
      _pinnedUser = null;
      _pinnedBot = null;
      _editing = null;
      _project = null;
      _persona = null;
      _compareModel = null;
      _greeting = Greetings.pick(_llm.nickname);
    });
  }

  Future<void> _openConversation(Conversation c, {Project? project}) async {
    if (_sending) return;
    setState(() {
      _loadingConversation = true;
      _conversationId = c.id;
      _messages.clear();
      _pinnedUser = null;
      _pinnedBot = null;
    });
    try {
      final loaded = await _repo.loadMessages(c.id);
      final proj = project ?? await _projectFor(c.projectId);
      if (!mounted) return;
      setState(() {
        _messages.addAll(loaded);
        _project = proj;
      });
      _scrollToEnd(jump: true);
      for (final m in loaded.where((m) => m.imagePath != null)) {
        _restoreImage(m);
      }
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

  /// Ajoute un fichier : les PDF deviennent des images de pages, les audios sont transcrits.
  Future<bool> _ingest(String name, Uint8List? bytes, String? mime) async {
    if (bytes == null || mime == null) return _addAttachment(name, bytes, mime);
    if (mime == 'application/pdf') {
      _toast('Lecture du PDF…');
      final pages = await BackgroundService.renderPdf(bytes, maxPages: 4);
      if (pages.isEmpty) {
        _toast('Impossible de lire ce PDF.');
        return true;
      }
      final base = name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
      var n = 1;
      for (final pg in pages) {
        if (!_addAttachment('${base}_p$n.jpg', pg, 'image/jpeg')) return false;
        n++;
      }
      if (pages.length >= 4) _toast('Seules les 4 premières pages sont lues.');
      return true;
    }
    if (mime.startsWith('audio/')) {
      if (!_audio.configured) {
        _toast('Pour transcrire un audio, ajoute tes identifiants Cloudflare (Paramètres > Capacités).');
        return true;
      }
      _toast('Transcription en cours…');
      try {
        final text = await _audio.transcribe(bytes);
        final data = Uint8List.fromList(utf8.encode('Transcription de $name :\n$text'));
        return _addAttachment('$name.txt', data, 'text/plain');
      } on ImageGenException catch (e) {
        _toast(e.message);
        return true;
      } catch (_) {
        _toast('Transcription impossible pour le moment.');
        return true;
      }
    }
    return _addAttachment(name, bytes, mime);
  }

  Future<void> _checkIncoming() async {
    final d = await BackgroundService.getInitial();
    if (d != null) await _handleIncoming(d);
  }

  Future<void> _handleIncoming(Map<String, dynamic> d) async {
    if (!mounted) return;
    final type = d['type'];
    if (type == 'shortcut') {
      switch (d['action']) {
        case 'new_chat':
          _newChat();
        case 'voice':
          await _toggleVoiceMode();
        case 'image':
          setState(() => _imageMode = true);
      }
      return;
    }
    if (type == 'share') {
      if (_sending) return;
      if (_messages.isNotEmpty) _newChat();
      final text = ((d['text'] as String?) ?? '').trim();
      if (text.isNotEmpty) {
        _controller.text = text;
        _controller.selection = TextSelection.collapsed(offset: text.length);
      }
      final files = (d['files'] as List?) ?? const [];
      for (final f in files) {
        final m = Map<String, dynamic>.from(f as Map);
        final name = (m['name'] ?? 'fichier').toString();
        var mime = (m['mime'] ?? '').toString();
        if (mime.isEmpty || mime == 'application/octet-stream') {
          mime = Attachment.mimeFromExtension(name.split('.').last) ?? '';
        }
        final bytes = m['bytes'];
        if (!await _ingest(name, bytes is Uint8List ? bytes : null, mime.isEmpty ? null : mime)) {
          break;
        }
      }
      if (mounted) {
        setState(() {});
        _toast('Contenu reçu : ajoute ta question puis envoie.');
        _focus.requestFocus();
      }
    }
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
        if (!await _ingest(f.name, f.bytes, mime)) break;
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
            _menuTile(ctx, Icons.theater_comedy_outlined, 'Personnalité', 'persona'),
            _menuTile(ctx, Icons.compare_arrows_rounded,
                _compareModel != null ? 'Annuler la comparaison' : 'Comparer deux modèles', 'compare'),
            _menuTile(ctx, Icons.record_voice_over_outlined,
                _voiceMode ? 'Arrêter la conversation vocale' : 'Conversation vocale', 'voice'),
            _menuTile(ctx, Icons.brush_outlined,
                _imageMode ? 'Annuler la création d\'image' : 'Créer une image', 'image'),
            _menuTile(ctx, Icons.public_rounded,
                _webSearch ? 'Désactiver la recherche web' : 'Recherche web', 'web'),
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
      case 'persona':
        await _pickPersona();
      case 'compare':
        await _pickCompare();
      case 'voice':
        await _toggleVoiceMode();
      case 'image':
        setState(() => _imageMode = !_imageMode);
      case 'web':
        setState(() => _webSearch = !_webSearch);
        await SettingsService.setWebSearch(_webSearch);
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
            final was = _listening;
            setState(() => _listening = false);
            if (was && (_autoSend || _voiceMode) && !_sending) {
              if (_controller.text.trim().isNotEmpty) {
                _send();
              } else if (_voiceMode) {
                setState(() => _voiceMode = false);
                _toast('Conversation vocale arrêtée : je n\'ai rien entendu.');
              }
            }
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
      _sttLocales = await _stt.locales();
    }
    _textBeforeListening = _controller.text.trim();
    if (mounted) setState(() => _listening = true);
    await _stt.listen(
      localeId: _pickLocale(),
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

  String? _pickLocale() {
    if (_sttLang == 'auto') return null;
    final match = _sttLocales
        .where((l) => l.localeId.toLowerCase().startsWith(_sttLang))
        .toList();
    return match.isNotEmpty ? match.first.localeId : null;
  }

  // ----------------------------------------------------------------- envoi

  void _scrollUserToTop({int tries = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _userKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
        _scheduleMeasure();
      } else if (tries < 3 && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        _scrollUserToTop(tries: tries + 1);
      }
    });
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final uh = _userKey.currentContext?.size?.height ?? _userH;
      final bh = _botKey.currentContext?.size?.height ?? _botH;
      if ((uh - _userH).abs() > 0.5 || (bh - _botH).abs() > 0.5) {
        setState(() {
          _userH = uh;
          _botH = bh;
        });
      }
    });
  }

  void _stop() {
    _stopRequested = true;
    _sub?.cancel();
    final d = _done;
    if (d != null && !d.isCompleted) d.complete();
  }

  void _startEdit(ChatMessage m) {
    if (_sending) return;
    setState(() {
      _editing = m;
      _controller.text = m.content;
      _controller.selection = TextSelection.collapsed(offset: m.content.length);
      _pending
        ..clear()
        ..addAll(m.attachments);
    });
    _focus.requestFocus();
  }

  void _cancelEdit() {
    setState(() {
      _editing = null;
      _controller.clear();
      _pending.clear();
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    final atts = preset == null ? List<Attachment>.of(_pending) : <Attachment>[];
    if ((text.isEmpty && atts.isEmpty) || _sending) return;
    if (_speaking != null) {
      BackgroundService.stopSpeaking();
      _speaking = null;
    }
    final wasListening = _listening;

    // Modification d'un message : on supprime ce message et tout ce qui le suit.
    final edited = _editing;
    if (edited != null) {
      final idx = _messages.indexOf(edited);
      setState(() {
        if (idx >= 0) _messages.removeRange(idx, _messages.length);
        _editing = null;
      });
    }
    final imageRequested = _imageMode || ImageIntent.matches(text);
    _imageMode = false;
    _controller.clear();
    _pending.clear();

    final userMsg = ChatMessage.local('user', text, attachments: atts)
      ..pendingSend = true;
    // Le bouton passe tout de suite en « stop » et la bulle monte en haut.
    setState(() {
      _messages.add(userMsg);
      _sending = true;
      _stopRequested = false;
      _listening = false;
      _pinnedUser = userMsg;
      _pinnedBot = null;
      _userH = 0;
      _botH = 0;
    });
    AppState.haptic();
    _scrollUserToTop();
    if (wasListening) await _stt.stop();

    // Sauvegarde du message de l'utilisateur (texte + nom des fichiers)
    final saved = [
      if (text.isNotEmpty) text,
      for (final a in atts) '📎 ${a.name}',
    ].join('\n');
    await _persist(() async {
      if (!_saveHistory) return;
      final id0 = _conversationId;
      if (edited != null && id0 != null) await _repo.deleteFrom(id0, edited.createdAt);
      if (_repo.enabled && _conversationId == null) {
        final c = await _repo.createConversation(_titleFrom(saved), projectId: _project?.id);
        _conversationId = c.id;
        _needsTitle = true;
      }
      final id = _conversationId;
      if (id != null) {
        final t = await _repo.addMessage(id, 'user', saved);
        if (t != null) userMsg.createdAt = t;
      }
    });

    if (_memoryOn) {
      final req = MemoryTags.explicitRequest(text);
      if (req != null) {
        await _saveFacts(["L'utilisateur a demandé de retenir : $req"]);
      }
    }

    await _generate(userMsg, image: imageRequested);
  }

  Future<void> _regenerate() async {
    if (_sending || _messages.isEmpty || _messages.last.isUser) return;
    final idx = _messages.lastIndexWhere((m) => m.isUser);
    if (idx < 0) return;
    final lastUser = _messages[idx];
    final removed = _messages.last;
    final wasImage = removed.attachments.any((a) => a.isImage);
    final carry = removed.isError
        ? <ReplyVersion>[]
        : (removed.versions.isNotEmpty
            ? List<ReplyVersion>.of(removed.versions)
            : [ReplyVersion.from(removed)]);
    setState(() {
      _messages.removeLast();
      _sending = true;
      _stopRequested = false;
      _pinnedUser = lastUser;
      _pinnedBot = null;
    });
    if (!removed.isError) {
      await _persist(() async {
        final id = _conversationId;
        if (id != null) await _repo.deleteLastModelMessage(id);
      });
    }
    await _generate(lastUser, image: wasImage, carry: carry);
  }

  String _queryFor(ChatMessage userMsg) {
    var q = userMsg.content.trim().replaceAll('\n', ' ');
    if (q.split(RegExp(r'\s+')).length < 4) {
      final idx = _messages.indexOf(userMsg);
      for (var i = idx - 1; i >= 0; i--) {
        final prev = _messages[i];
        if (prev.isUser && prev.content.trim().isNotEmpty) {
          q = '${prev.content.trim()} $q';
          break;
        }
      }
    }
    return q.length > 300 ? q.substring(0, 300) : q;
  }

  void _dropBot(ChatMessage bot) {
    if (!mounted) return;
    setState(() {
      _messages.remove(bot);
      if (identical(_pinnedBot, bot)) _pinnedBot = null;
    });
  }

  Future<void> _makeTitle(String id, String question, String answer) async {
    try {
      final a = answer.length > 300 ? answer.substring(0, 300) : answer;
      final t = await _llm.complete(
        'Message : $question\nRéponse : $a',
        system: "Écris un titre de 3 à 6 mots (sans guillemets ni point final) pour cette "
            "conversation, dans la langue de l'utilisateur. Réponds uniquement avec le titre.",
      );
      final title = t.replaceAll(RegExp(r'["«»\n]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (title.isEmpty || title.length > 80) return;
      await _repo.renameConversation(id, title);
      await _refreshHistory();
    } catch (_) {}
  }

  Future<void> _generateImage(
    ChatMessage userMsg,
    ChatMessage bot,
    List<ReplyVersion> carry,
  ) async {
    final request = userMsg.content.trim();
    final ctx = _imageContext;
    _imageContext = null;
    if (request.isEmpty) {
      throw ImageGenException("Décris l'image que tu veux créer.");
    }
    setState(() => bot.status = "Création de l'image…");

    // Le modèle d'image comprend mieux un prompt détaillé en anglais.
    var prompt = request;
    try {
      final better = await _llm.complete(
        ctx == null ? request : '$ctx. Modification demandée : $request',
        system: "Tu transformes la demande de l'utilisateur en un prompt détaillé pour un "
            "modèle de génération d'images. Réponds uniquement avec le prompt, en anglais, "
            "sur une seule ligne, sans guillemets (sujet, style, lumière, composition).",
      );
      final line = better.split('\n').first.trim();
      if (line.isNotEmpty && line.length < 1500) prompt = line;
    } catch (_) {}
    if (_stopRequested) {
      _dropBot(bot);
      return;
    }

    final bytes = await _imageGen.generate(prompt);
    if (_stopRequested) {
      _dropBot(bot);
      return;
    }
    final att = Attachment(
      name: 'ulysse_${DateTime.now().millisecondsSinceEpoch}.jpg',
      mimeType: 'image/jpeg',
      bytes: bytes,
    );
    final full = ctx == null ? request : '$ctx — $request';
    final caption = full.length > 160 ? '${full.substring(0, 160)}…' : full;
    final text = '[Image générée : $caption]';
    AppState.haptic();
    if (mounted) {
      setState(() {
        bot.status = null;
        bot.attachments = [att];
        bot.content = text;
        if (carry.isNotEmpty) {
          bot.versions = [...carry, ReplyVersion.from(bot)];
          bot.versionIndex = bot.versions.length - 1;
        }
      });
    }
    if (_background && _lifecycle != AppLifecycleState.resumed) {
      BackgroundService.notify('${AppStrings.appName} a créé ton image', caption);
    }
    await _persist(() async {
      final id = _conversationId;
      if (_saveHistory && id != null) {
        String? path;
        try {
          path = await _repo.uploadImage(bytes);
        } catch (_) {}
        final t = await _repo.addMessage(id, 'model', text, imagePath: path);
        if (t != null) bot.createdAt = t;
      }
    });
  }

  Future<void> _generate(
    ChatMessage userMsg, {
    bool image = false,
    List<ReplyVersion> carry = const [],
  }) async {
    final bot = ChatMessage.local('model', '');
    try {
      if (_stopRequested) return;
      _llm.personaContext = _persona?.prompt ?? '';
      final proj = _project;
      _llm.projectContext = (proj != null && proj.instructions.trim().isNotEmpty)
          ? 'Projet « ${proj.name} » : ${proj.instructions.trim()}'
          : '';
      if (_background) {
        if (!_askedNotif) {
          _askedNotif = true;
          await BackgroundService.requestPermission();
        }
        BackgroundService.start();
      }
      setState(() {
        _messages.add(bot);
        _pinnedBot = bot;
      });
      _scheduleMeasure();

      if (image) {
        await _generateImage(userMsg, bot, carry);
        return;
      }

      // Recherche web (si activée)
      String? webContext;
      if (_webSearch && userMsg.content.trim().isNotEmpty) {
        final query = _queryFor(userMsg);
        setState(() {
          bot.status = 'Recherche sur le web…';
          bot.steps = ['Recherche sur le web : « $query »'];
        });
        try {
          final results = await _search.search(query);
          if (_stopRequested) {
            _dropBot(bot);
            return;
          }
          if (results.isNotEmpty) {
            bot.sources = results;
            webContext = SearchResult.formatForPrompt(results);
          } else {
            _toast('Aucun résultat web, réponse sans recherche.');
          }
        } on WebSearchException catch (e) {
          _toast(e.message);
        } catch (_) {
          _toast('Recherche web indisponible, réponse sans internet.');
        }
        if (!mounted) return;
        setState(() => bot.status = null);
      }
      if (_stopRequested) {
        _dropBot(bot);
        return;
      }

      // Réponse en streaming (annulable avec le bouton stop)
      final history = _messages
          .where((m) =>
              m != bot &&
              !m.isError &&
              (m.content.trim().isNotEmpty || m.attachments.isNotEmpty))
          .toList();
      final buffer = StringBuffer();
      final done = Completer<void>();
      _done = done;
      _sub = _llm
          .streamReply(
            history,
            webContext: webContext,
            onFallback: (m) =>
                _toast('Le modèle était saturé : Ulysse a utilisé $m.'),
            onSent: () {
              if (mounted) setState(() => userMsg.pendingSend = false);
            },
          )
          .listen(
        (chunk) {
          buffer.write(chunk);
          if (!mounted) return;
          final parsed = ReplyParser.parse(buffer.toString());
          setState(() {
            bot.thinking = parsed.thinking;
            bot.thinkingOpen = parsed.thinkingOpen;
            if (parsed.thinking.isNotEmpty && bot.thinkStart == null) {
              bot.thinkStart = DateTime.now();
            }
            if (!parsed.thinkingOpen &&
                bot.thinkStart != null &&
                bot.thinkSeconds == null) {
              bot.thinkSeconds = DateTime.now().difference(bot.thinkStart!).inSeconds;
            }
            bot.content = ActionTags.clean(MemoryTags.clean(parsed.answer));
          });
        },
        onError: (Object e, StackTrace st) {
          if (!done.isCompleted) done.completeError(e, st);
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );
      await done.future;

      final parsedFinal = ReplyParser.parse(buffer.toString());
      bot.thinking = parsedFinal.thinking;
      bot.thinkingOpen = false;
      final shown = ActionTags.clean(MemoryTags.clean(parsedFinal.answer));
      bot.actions = ActionTags.extract(parsedFinal.answer);
      if (shown.trim().isEmpty) {
        if (_stopRequested) {
          _dropBot(bot);
          return;
        }
        throw LlmException("Ulysse n'a rien répondu. Reformule ta question.");
      }
      AppState.haptic();
      if (_background && _lifecycle != AppLifecycleState.resumed) {
        BackgroundService.notify(
            '${AppStrings.appName} a répondu', _preview(shown));
      }
      if (mounted) {
        setState(() {
          bot.content = shown;
          if (carry.isNotEmpty) {
            bot.versions = [...carry, ReplyVersion.from(bot)];
            bot.versionIndex = bot.versions.length - 1;
          }
        });
      }
      await _persist(() async {
        final id = _conversationId;
        if (_saveHistory && id != null) {
          final t = await _repo.addMessage(id, 'model', shown);
          if (t != null) bot.createdAt = t;
        }
      });
      final convId = _conversationId;
      if (_needsTitle && _autoTitle && convId != null && _saveHistory) {
        _needsTitle = false;
        unawaited(_makeTitle(convId, userMsg.content, shown));
      }
      final cmp = _compareModel;
      if (cmp != null) {
        _compareModel = null;
        await _runCompare(bot, history, cmp, webContext);
      }
      if (_voiceMode && mounted) _speak(bot);
      if (_memoryOn) {
        final facts = MemoryTags.extract(buffer.toString());
        if (facts.isNotEmpty) {
          final n = await _saveFacts(facts);
          if (n > 0 && mounted) {
            setState(() => bot.memoryNote = 'Mémoire mise à jour');
          }
        }
      }
    } catch (e) {
      if (_background && _lifecycle != AppLifecycleState.resumed) {
        _retryOnResume = true;
        BackgroundService.notify(
            "${AppStrings.appName} n'a pas pu répondre",
            'Touche pour revenir et réessayer.');
      }
      if (!mounted) return;
      setState(() {
        _voiceMode = false;
        bot.content = e is LlmException
            ? e.message
            : e is ImageGenException
                ? e.message
                : 'Erreur inattendue : $e';
        bot.isError = true;
        bot.status = null;
      });
    } finally {
      if (_background) BackgroundService.stop();
      _sub = null;
      _done = null;
      if (mounted) {
        setState(() {
          userMsg.pendingSend = false;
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
        initial: _initial,
        onConversations: _openConversations,
        onRetrospective: _openRetrospective,
        onProjects: _openProjects,
        onGallery: _openGallery,
        onExport: _export,
        onSelect: _openConversation,
        onNew: _newChat,
        onDelete: _deleteConversation,
        onRename: _renameConversation,
        onSettings: _openSettings,
      ),
      appBar: AppBar(
        leadingWidth: 70,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Builder(
            builder: (ctx) => _barCircle(
              p,
              icon: Icons.menu_rounded,
              tooltip: 'Menu',
              onTap: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
        ),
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
                const Text('Ulysse', style: TextStyle(height: 1.1)),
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
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _barCircle(
              p,
              icon: Icons.add_rounded,
              tooltip: AppStrings.newChat,
              onTap: _sending ? null : _newChat,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  _buildBody(p),
                  if (_showJump && _messages.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 12,
                      child: Center(child: _jumpButton(p)),
                    ),
                ],
              ),
            ),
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
    return LayoutBuilder(
      builder: (context, cons) {
        final spacer = _pinnedUser == null
            ? 0.0
            : math.max(0.0, cons.maxHeight - _userH - _botH - 40);
        _lastSpacer = spacer;
        return ListView.builder(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          itemCount: _messages.length + 1,
          itemBuilder: (context, i) {
            if (i == _messages.length) return SizedBox(height: spacer);
            final m = _messages[i];
            final last = i == _messages.length - 1;
            Widget item = MessageBubble(
              message: m,
              streaming: _sending && last && !m.isUser,
              onRegenerate: (!_sending && last && !m.isUser) ? _regenerate : null,
          onEdit: (m.isUser && !_sending) ? () => _startEdit(m) : null,
          onSpeak: m.isUser ? null : () => _speak(m),
          speaking: identical(_speaking, m),
          onImageEdit: _editImage,
          onAction: _runAction,
          onVersion: (d) => _switchVersion(m, d),
            );
            if (identical(m, _pinnedUser)) {
              item = _measured(_userKey, item);
            } else if (identical(m, _pinnedBot)) {
              item = _measured(_botKey, item);
            }
            return item;
          },
        );
      },
    );
  }

  Widget _measured(GlobalKey key, Widget child) {
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleMeasure();
        return true;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(key: key, child: child),
      ),
    );
  }

  Widget _buildWelcome(AppPalette p) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icon/logo_mark.png',
              width: 84,
              height: 84,
              color: p.accent,
              colorBlendMode: BlendMode.srcIn,
            ),
            const SizedBox(height: 28),
            Text(
              _greeting,
              textAlign: TextAlign.center,
              style: AppFonts.content(context, size: 27, height: 1.25),
            ),
            if (_llm.needsKey) ...[
              const SizedBox(height: 32),
              NebulaButton(
                label: 'Ajouter ma clé gratuite',
                icon: Icons.key_rounded,
                onPressed: _openKeySetup,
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
    double size = 40,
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
              width: size,
              height: size,
              child: Icon(icon, size: 20, color: filled ? p.onAccent : p.text),
            ),
          ),
        ),
      ),
    );
  }

  Widget _barCircle(
    AppPalette p, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Center(
      child: _circle(p, icon: icon, tooltip: tooltip, onTap: onTap, size: 42),
    );
  }

  Widget _webPill(AppPalette p) {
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
          Icon(Icons.public_rounded, size: 16, color: p.text),
          const SizedBox(width: 6),
          const Text('Recherche web', style: TextStyle(fontSize: 13)),
          IconButton(
            tooltip: 'Désactiver',
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            icon: const Icon(Icons.close_rounded),
            onPressed: () {
              setState(() => _webSearch = false);
              SettingsService.setWebSearch(false);
            },
          ),
        ],
      ),
    );
  }

  Widget _infoPill(AppPalette p, IconData icon, String label, VoidCallback onClose) {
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
          Icon(icon, size: 16, color: p.text),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            icon: const Icon(Icons.close_rounded),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }

  Widget _imagePill(AppPalette p) {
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
          Icon(Icons.brush_outlined, size: 16, color: p.text),
          const SizedBox(width: 6),
          const Text("Créer une image", style: TextStyle(fontSize: 13)),
          IconButton(
            tooltip: 'Annuler',
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => setState(() => _imageMode = false),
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
          if (_editing != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 16, color: p.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Modification du message',
                        style: TextStyle(color: p.muted, fontSize: 13.5)),
                  ),
                  GestureDetector(
                    onTap: _cancelEdit,
                    child: Icon(Icons.close_rounded, size: 18, color: p.muted),
                  ),
                ],
              ),
            ),
          if (_webSearch || _imageMode || _voiceMode || _project != null || _persona != null || _compareModel != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    if (_webSearch)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _webPill(p),
                      ),
                    if (_imageMode)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _imagePill(p),
                      ),
                    if (_voiceMode)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _infoPill(p, Icons.record_voice_over_outlined,
                            'Conversation vocale', _toggleVoiceMode),
                      ),
                    if (_persona != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _infoPill(p, _persona!.icon, _persona!.name,
                            () => setState(() => _persona = null)),
                      ),
                    if (_compareModel != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _infoPill(p, Icons.compare_arrows_rounded,
                            'vs ${_shortModel(_compareModel!)}',
                            () => setState(() => _compareModel = null)),
                      ),
                    if (_project != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _infoPill(p, Icons.folder_outlined,
                            _project!.name, () => setState(() => _project = null)),
                      ),
                  ],
                ),
              ),
            ),
          if (_pending.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pending.length,
                  separatorBuilder: (context, i) => const SizedBox(width: 10),
                  itemBuilder: (context, i) => AttachmentTile(
                    attachment: _pending[i],
                    size: 92,
                    onRemove: () => setState(() => _pending.removeAt(i)),
                  ),
                ),
              ),
            ),
          TextField(
            controller: _controller,
            focusNode: _focus,
            minLines: 1,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            style: AppFonts.content(context, size: 16.5, height: 1.35),
            decoration: InputDecoration(
              hintText: _listening
                  ? "Je t'écoute…"
                  : _imageMode
                      ? "Décris l'image à créer…"
                      : AppStrings.inputHint,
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
                      onTap: _stop,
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

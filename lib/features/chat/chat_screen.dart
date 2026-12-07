import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/mock_ai_service.dart';
import '../../core/models.dart';
import '../../core/tts_service.dart';
import '../../core/navigation.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_waveform.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _composer = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  final _ai = MockAiService();
  final _tts = TtsService();
  AurelApiClient? _api;

  bool _isStreaming = false;
  bool _live = false;
  String _streamingText = '';
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom(immediate: true);
      _checkBackend();
    });
  }

  Future<void> _checkBackend() async {
    final app = context.read<AppController>();
    final api = await app.apiForRequest();
    _api = api;
    try {
      final health = await api.health();
      if (!mounted) return;
      setState(() {
        _live = health['sarvam'] == true && health['database'] == true;
      });
    } catch (_) {
      if (mounted) setState(() => _live = false);
    }
  }

  @override
  void dispose() {
    _requestId++;
    unawaited(_tts.dispose());
    _composer.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _playAloud(String text) async {
    final app = context.read<AppController>();
    try {
      final api = _api ?? await app.apiForRequest();
      _api = api;
      await _tts.speak(
        api: api,
        app: app,
        text: text,
        language: 'en-IN',
      );
    } catch (error) {
      if (!mounted) return;
      showAurToast(
        context,
        error is AurelApiException ? error.message : 'Could not play speech',
        icon: Icons.error_outline_rounded,
      );
    }
  }

  void _scrollToBottom({bool immediate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent + 120;
      if (immediate) {
        _scrollController.jumpTo(target.clamp(0, _scrollController.position.maxScrollExtent));
      } else {
        _scrollController.animateTo(
          target.clamp(0, _scrollController.position.maxScrollExtent),
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    if (_isStreaming) return;
    final app = context.read<AppController>();
    final text = (preset ?? _composer.text).trim();
    if (text.isEmpty) return;
    final conversation = app.conversationById(widget.conversationId);
    if (conversation == null) return;

    if (!_live && app.usage.textExhausted) {
      await showAurConfirm(
        context: context,
        title: 'Text allowance reached',
        message:
            'You’ve used all ${app.usage.textLimit} text messages in this period. Voice and text allowances reset on the first of the month.',
        confirmLabel: 'View plans',
      );
      if (mounted) context.push('/subscription');
      return;
    }

    _composer.clear();
    _focusNode.unfocus();
    app.appendMessage(
      widget.conversationId,
      Message(id: newId('msg'), role: MessageRole.user, content: text, createdAt: DateTime.now()),
    );
    app.recordTextMessage();

    setState(() {
      _isStreaming = true;
      _streamingText = '';
    });
    _scrollToBottom();

    final requestId = ++_requestId;
    var assistantText = '';
    var usedLive = false;

    if (_live) {
      try {
        final api = _api ?? await app.apiForRequest();
        _api = api;
        final reply = await api.chat(
          prompt: text,
          history: [
            for (final message in conversation.messages)
              {
                'role': message.role == MessageRole.user ? 'user' : 'assistant',
                'content': message.content,
              },
          ],
        );
        if (reply.usage != null) app.applyAurelUsage(reply.usage!);
        assistantText = reply.reply.trim();
        usedLive = assistantText.isNotEmpty;
        if (usedLive) await _animateReply(assistantText, requestId);
      } on AurelApiException catch (error) {
        if (!mounted || requestId != _requestId) return;
        if (error.code == 'quota_exceeded') {
          setState(() => _isStreaming = false);
          final go = await showAurConfirm(
            context: context,
            title: 'Text allowance reached',
            message: error.message,
            confirmLabel: 'View plans',
          );
          if (go && mounted) context.push('/subscription');
          return;
        }
        if (mounted) {
          setState(() => _live = false);
          showAurToast(
            context,
            'Live backend unavailable — using a local demo reply',
            icon: Icons.wifi_off_rounded,
          );
        }
      } catch (_) {
        if (mounted) {
          setState(() => _live = false);
          showAurToast(
            context,
            'Live backend unavailable — using a local demo reply',
            icon: Icons.wifi_off_rounded,
          );
        }
      }
    }

    if (!usedLive) {
      final buffer = StringBuffer();
      await for (final chunk in _ai.streamReply(
        prompt: text,
        style: app.settings.responseStyle,
        history: conversation.messages,
      )) {
        if (!mounted || requestId != _requestId) return;
        buffer.write(chunk);
        setState(() => _streamingText = buffer.toString());
        _scrollToBottom();
      }
      assistantText = buffer.toString().trim();
    }

    if (!mounted || requestId != _requestId) return;
    if (assistantText.isEmpty) {
      setState(() => _isStreaming = false);
      return;
    }
    final currentConversation = app.conversationById(widget.conversationId);
    if (currentConversation != null) {
      app.appendMessage(
        widget.conversationId,
        Message(
          id: newId('msg'),
          role: MessageRole.assistant,
          content: assistantText,
          createdAt: DateTime.now(),
        ),
      );
    }
    setState(() {
      _isStreaming = false;
      _streamingText = '';
    });
    _scrollToBottom();
  }

  Future<void> _animateReply(String text, int requestId) async {
    final buffer = StringBuffer();
    final tokens = text.split(RegExp(r'\s+'));
    for (var index = 0; index < tokens.length; index++) {
      if (!mounted || requestId != _requestId) return;
      buffer.write(tokens[index]);
      if (index != tokens.length - 1) buffer.write(' ');
      setState(() => _streamingText = buffer.toString());
      _scrollToBottom();
      await Future<void>.delayed(const Duration(milliseconds: 18));
    }
  }

  Future<void> _showMessageActions(Message message) async {
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MESSAGE', style: AurType.label(context, letterSpacing: 1.8)),
          const SizedBox(height: 10),
          Text(
            message.content,
            style: AurType.serifText(context, size: 23, height: 1.3),
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 22),
          AurButton(
            label: 'Save to memory',
            icon: Icons.bookmark_add_outlined,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              _showSaveMemory(message.content);
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'Copy text',
            icon: Icons.copy_rounded,
            style: AurButtonStyle.secondary,
            onTap: () {
              Clipboard.setData(ClipboardData(text: message.content));
              Navigator.of(context).pop();
              showAurToast(context, 'Copied to clipboard', icon: Icons.check_rounded);
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'Read aloud',
            icon: Icons.volume_up_outlined,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              _playAloud(message.content);
            },
            expand: true,
          ),
        ],
      ),
    );
  }

  Future<void> _showSaveMemory(String text) async {
    final app = context.read<AppController>();
    final controller = TextEditingController(text: text);
    var category = MemoryCategory.idea;
    var memoryEnabled = app.settings.memoryEnabled;

    await showAurSheet<void>(
      context: context,
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          final aur = context.aur;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Save a memory', style: AurType.display(context, size: 31)),
              const SizedBox(height: 8),
              Text(
                'Edit the exact wording first. Only this text is stored — not the full conversation.',
                style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.5),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: controller,
                minLines: 3,
                maxLines: 6,
                onChanged: (_) => setSheetState(() {}),
                style: AurType.serifText(context, size: 19, height: 1.35),
                decoration: const InputDecoration(labelText: 'Memory text'),
              ),
              const SizedBox(height: 16),
              Text('CATEGORY', style: AurType.label(context)),
              const SizedBox(height: 9),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: MemoryCategory.values.map((c) {
                  final selected = c == category;
                  return GestureDetector(
                    onTap: () => setSheetState(() => category = c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? aur.ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: selected ? Colors.transparent : aur.hairline),
                      ),
                      child: Text(
                        c.label,
                        style: AurType.sansStyle(
                          context,
                          size: 11,
                          color: selected ? aur.bg : aur.inkMuted,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              if (!memoryEnabled) ...[
                AurInfoNote(
                  text: 'Memory is paused. Enable it to store this memory.',
                  icon: Icons.pause_circle_outline_rounded,
                  color: aur.danger,
                ),
                const SizedBox(height: 10),
                AurButton(
                  label: 'Enable memory',
                  onTap: () {
                    app.setMemoryEnabled(true);
                    setSheetState(() => memoryEnabled = true);
                  },
                  style: AurButtonStyle.secondary,
                  small: true,
                  expand: true,
                ),
              ],
              const SizedBox(height: 16),
              AurButton(
                label: 'Save to memory',
                icon: Icons.bookmark_add_outlined,
                expand: true,
                enabled: memoryEnabled && controller.text.trim().isNotEmpty,
                onTap: () {
                  if (controller.text.trim().isEmpty) return;
                  app.addMemory(
                    content: controller.text,
                    category: category,
                    source: 'Saved from a conversation',
                  );
                  Navigator.of(context).pop();
                  showAurToast(this.context, 'Memory saved', icon: Icons.check_rounded);
                },
              ),
              const SizedBox(height: 4),
              Center(
                child: Text(
                  'You can edit or delete this at any time.',
                  style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                ),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _rename() async {
    final app = context.read<AppController>();
    final conversation = app.conversationById(widget.conversationId);
    if (conversation == null) return;
    final controller = TextEditingController(text: conversation.title);
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rename conversation', style: AurType.display(context, size: 30)),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            autofocus: true,
            style: AurType.sansStyle(context, size: 14),
            decoration: const InputDecoration(hintText: 'Conversation title'),
          ),
          const SizedBox(height: 16),
          AurButton(
            label: 'Save title',
            onTap: () {
              app.renameConversation(widget.conversationId, controller.text);
              Navigator.of(context).pop();
            },
            expand: true,
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> _showConversationMenu() async {
    final app = context.read<AppController>();
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Conversation', style: AurType.display(context, size: 30)),
          const SizedBox(height: 18),
          AurButton(
            label: 'New conversation',
            icon: Icons.add_comment_outlined,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              final conversation = app.createConversation();
              context.pushReplacement('/chat/${conversation.id}');
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'Rename',
            icon: Icons.edit_outlined,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              _rename();
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'Delete conversation',
            icon: Icons.delete_outline_rounded,
            style: AurButtonStyle.danger,
            onTap: () async {
              Navigator.of(context).pop();
              final confirmed = await showAurConfirm(
                context: context,
                title: 'Delete this conversation?',
                message: 'Messages in this conversation will be removed from this device.',
                confirmLabel: 'Delete',
                danger: true,
              );
              if (confirmed && mounted) {
                app.deleteConversation(widget.conversationId);
                popOrGo(context, fallback: '/ai');
                showAurToast(context, 'Conversation deleted', icon: Icons.check_rounded);
              }
            },
            expand: true,
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              _live
                  ? 'Live conversation · Sarvam + DeepSeek via the AUREL backend'
                  : 'Demo conversation · replies are generated on-device',
              style: AurType.sansStyle(context, size: 9.5, color: context.aur.inkFaint),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final conversation = app.conversationById(widget.conversationId);

    if (conversation == null) {
      return AurelScaffold(
        child: Column(
          children: [
            const AurTopBar(showBack: true),
            const Expanded(
              child: AurEmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Conversation not found',
                message: 'It may have been deleted. Start a new thread instead.',
              ),
            ),
          ],
        ),
      );
    }

    final messages = conversation.messages;
    final isEmpty = messages.isEmpty && !_isStreaming;

    return AurelScaffold(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(
              children: [
                GlassIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Back',
                  onTap: () => popOrGo(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CONVERSATION', style: AurType.label(context, size: 7.3, letterSpacing: 1.5)),
                      const SizedBox(height: 3),
                      Text(
                        conversation.title,
                        style: AurType.serifText(context, size: 19),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                GlassIconButton(
                  icon: Icons.add_comment_outlined,
                  tooltip: 'New conversation',
                  size: 40,
                  onTap: () {
                    final created = app.createConversation();
                    context.pushReplacement('/chat/${created.id}');
                  },
                ),
                const SizedBox(width: 7),
                GlassIconButton(
                  icon: Icons.more_horiz_rounded,
                  tooltip: 'Conversation options',
                  size: 40,
                  onTap: _showConversationMenu,
                ),
              ],
            ),
          ),
          _ChatMetaBar(
            messageCount: messages.length,
            isStreaming: _isStreaming,
            live: _live,
            onHistory: () => context.push('/history'),
          ),
          Expanded(
            child: isEmpty
                ? _EmptyChat(
                    live: _live,
                    onSuggestion: (suggestion) => _send(suggestion),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                    physics: const BouncingScrollPhysics(),
                    itemCount: messages.length + (_isStreaming ? 1 : 0) + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Center(
                            child: Text(
                              relativeDay(conversation.createdAt).toUpperCase(),
                              style: AurType.label(
                                context,
                                size: 7.5,
                                letterSpacing: 1.4,
                                color: aur.inkFaint,
                              ),
                            ),
                          ),
                        );
                      }
                      if (index <= messages.length) {
                        final message = messages[index - 1];
                        return _MessageBubble(
                          message: message,
                          onMore: () => _showMessageActions(message),
                          onSave: () => _showSaveMemory(message.content),
                          onListen: () => _playAloud(message.content),
                        );
                      }
                      return _StreamingBubble(text: _streamingText);
                    },
                  ),
          ),
          _Composer(
            controller: _composer,
            focusNode: _focusNode,
            enabled: !_isStreaming,
            onSend: _send,
            onVoice: () {
              if (app.usage.voiceExhausted) {
                context.push('/subscription');
              } else {
                context.push('/live');
              }
            },
          ),
        ],
      ),
    );
  }
}

class _ChatMetaBar extends StatelessWidget {
  const _ChatMetaBar({
    required this.messageCount,
    required this.isStreaming,
    required this.live,
    required this.onHistory,
  });

  final int messageCount;
  final bool isStreaming;
  final bool live;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: aur.hairline.withValues(alpha: 0.6))),
      ),
      child: Row(
        children: [
          Icon(
            isStreaming ? Icons.graphic_eq_rounded : Icons.lock_outline_rounded,
            size: 12,
            color: aur.inkFaint,
          ),
          const SizedBox(width: 6),
          Text(
            isStreaming
                ? 'AUREL IS RESPONDING'
                : '$messageCount MESSAGES  ·  ${live ? 'LIVE' : 'DEMO'}',
            style: AurType.label(context, size: 7.1, letterSpacing: 1.1, color: aur.inkFaint),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onHistory,
            child: Text(
              'HISTORY',
              style: AurType.label(context, size: 7.1, letterSpacing: 1.1, color: aur.brass),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.onMore,
    required this.onSave,
    required this.onListen,
  });

  final Message message;
  final VoidCallback onMore;
  final VoidCallback onSave;
  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final isUser = message.role == MessageRole.user;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(left: isUser ? 0 : 36, right: isUser ? 4 : 0, bottom: 5),
            child: Text(
              isUser ? 'YOU' : 'AUREL',
              style: AurType.label(
                context,
                size: 7.2,
                letterSpacing: 1.4,
                color: isUser ? aur.inkFaint : aur.brass,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser) ...[
                Container(
                  width: 27,
                  height: 27,
                  margin: const EdgeInsets.only(right: 9, top: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: aur.surface,
                    border: Border.all(color: aur.brass.withValues(alpha: 0.25)),
                  ),
                  child: Center(
                    child: Text(
                      'A',
                      style: AurType.serifText(context, size: 14, color: aur.brass),
                    ),
                  ),
                ),
              ],
              Flexible(
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * (isUser ? 0.77 : 0.84),
                  ),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: isUser
                        ? aur.brass.withValues(alpha: aur.isDark ? 0.13 : 0.14)
                        : aur.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(17),
                      topRight: const Radius.circular(17),
                      bottomLeft: Radius.circular(isUser ? 17 : 5),
                      bottomRight: Radius.circular(isUser ? 5 : 17),
                    ),
                    border: Border.all(
                      color: isUser
                          ? aur.brass.withValues(alpha: 0.2)
                          : aur.hairline.withValues(alpha: 0.85),
                    ),
                  ),
                  child: Text(
                    message.content,
                    style: isUser
                        ? AurType.sansStyle(context, size: 13.5, height: 1.55)
                        : AurType.serifText(context, size: 18, height: 1.4),
                  ),
                ),
              ),
            ],
          ),
          if (!isUser)
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 5),
              child: Row(
                children: [
                  _MessageAction(
                    icon: Icons.volume_up_outlined,
                    label: 'Listen',
                    onTap: onListen,
                  ),
                  const SizedBox(width: 12),
                  _MessageAction(
                    icon: Icons.bookmark_add_outlined,
                    label: 'Remember',
                    onTap: onSave,
                  ),
                  const SizedBox(width: 12),
                  _MessageAction(
                    icon: Icons.copy_rounded,
                    label: 'Copy',
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: message.content));
                      if (!context.mounted) return;
                      showAurToast(context, 'Copied to clipboard', icon: Icons.check_rounded);
                    },
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: onMore,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.more_horiz_rounded, size: 16, color: aur.inkFaint),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageAction extends StatelessWidget {
  const _MessageAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: aur.inkFaint),
          const SizedBox(width: 4),
          Text(label, style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint)),
        ],
      ),
    );
  }
}

class _StreamingBubble extends StatelessWidget {
  const _StreamingBubble({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 27,
            height: 27,
            margin: const EdgeInsets.only(right: 9, top: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: aur.surface,
              border: Border.all(color: aur.brass.withValues(alpha: 0.25)),
            ),
            child: Center(
              child: Text(
                'A',
                style: AurType.serifText(context, size: 14, color: aur.brass),
              ),
            ),
          ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: aur.surface.withValues(alpha: 0.92),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(17),
                  topRight: Radius.circular(17),
                  bottomLeft: Radius.circular(5),
                  bottomRight: Radius.circular(17),
                ),
                border: Border.all(color: aur.hairline.withValues(alpha: 0.85)),
              ),
              child: text.isEmpty
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 40,
                          child: AurWaveform(
                            height: 14,
                            barCount: 7,
                            barWidth: 2,
                            gap: 2.5,
                            color: aur.brass,
                            minHeightFactor: 0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Thinking',
                          style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted),
                        ),
                      ],
                    )
                  : Text(
                      text,
                      style: AurType.serifText(context, size: 18, height: 1.4),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.live, required this.onSuggestion});
  final bool live;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    const suggestions = [
      'What should I focus on today?',
      'Translate “where is the nearest station” into Hindi',
      'Help me explain AUREL in one sentence',
      'I want mornings to feel less reactive',
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 36, 26, 20),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: aur.surface,
              border: Border.all(color: aur.brass.withValues(alpha: 0.25)),
            ),
            child: Icon(Icons.graphic_eq_rounded, size: 30, color: aur.brass),
          ),
          const SizedBox(height: 24),
          Text(
            'What’s on\nyour mind?',
            textAlign: TextAlign.center,
            style: AurType.display(context, size: 40, height: 0.96),
          ),
          const SizedBox(height: 11),
          Text(
            'Type it, or use the mic to speak. AUREL keeps answers short unless you ask for more.',
            textAlign: TextAlign.center,
            style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.55),
          ),
          const SizedBox(height: 26),
          ...suggestions.map((suggestion) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: aur.surface.withValues(alpha: 0.7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: aur.hairline.withValues(alpha: 0.85)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSuggestion(suggestion),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.north_east_rounded, size: 13, color: aur.brass),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            suggestion,
                            style: AurType.sansStyle(context, size: 12, color: aur.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          Text(
            live ? 'LIVE REPLIES · SARVAM + DEEPSEEK' : 'DEMO REPLIES · GENERATED LOCALLY',
            style: AurType.label(context, size: 7.2, letterSpacing: 1.3, color: aur.inkFaint),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
    required this.onVoice,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Container(
      decoration: BoxDecoration(
        color: aur.bg.withValues(alpha: 0.94),
        border: Border(top: BorderSide(color: aur.hairline.withValues(alpha: 0.55))),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            GlassIconButton(
              icon: Icons.mic_none_rounded,
              tooltip: 'Talk instead',
              size: 44,
              iconSize: 20,
              color: aur.brass,
              onTap: onVoice,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(maxHeight: 130),
                decoration: BoxDecoration(
                  color: aur.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: aur.hairline),
                ),
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  style: AurType.sansStyle(context, size: 13.5, height: 1.45),
                  decoration: InputDecoration(
                    hintText: enabled ? 'Message AUREL…' : 'AUREL is responding…',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.fromLTRB(15, 13, 10, 13),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.only(right: 6, bottom: 5, top: 5),
                      child: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, child) {
                          final hasText = value.text.trim().isNotEmpty;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasText && enabled ? aur.ink : aur.surfaceHigh,
                            ),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              onPressed: hasText && enabled ? onSend : null,
                              icon: Icon(
                                Icons.arrow_upward_rounded,
                                size: 17,
                                color: hasText && enabled ? aur.bg : aur.inkFaint,
                              ),
                              tooltip: 'Send message',
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

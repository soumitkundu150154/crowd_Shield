import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ChatEntry {
  final String role; // 'user' or 'assistant'
  final String text;
  final DateTime timestamp;
  final bool isError;

  ChatEntry({
    required this.role,
    required this.text,
    DateTime? timestamp,
    this.isError = false,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, String> toApiMap() => {
        'role': role,
        'content': text,
      };
}

/// A sleek, ops-center AI Safety Copilot panel powered by Groq LLaMA 3.3.
/// Allows venue managers to ask questions, request incident assessments,
/// get dispatch recommendations, and coordinate crowd safety in real time.
class AiCopilotPanel extends StatefulWidget {
  final VoidCallback? onClose;

  const AiCopilotPanel({super.key, this.onClose});

  @override
  State<AiCopilotPanel> createState() => _AiCopilotPanelState();
}

class _AiCopilotPanelState extends State<AiCopilotPanel> {
  final _api = ApiService();
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();

  final List<ChatEntry> _messages = [];
  bool _isLoading = false;
  bool _hasGroqKey = false;
  String _modelName = 'openai/gpt-oss-20b';

  final List<String> _quickPrompts = [
    '🚨 Give me a complete venue situation briefing',
    '🚧 What should we do about active bottlenecks and high risk areas?',
    '🔄 Recommend crowd rerouting & exit gate adjustments',
    '📢 Draft a calm multilingual public announcement script',
    '👮 Where should security & medical personnel be deployed?',
  ];

  @override
  void initState() {
    super.initState();
    _checkAiStatus();
    // Initial welcome message
    _messages.add(
      ChatEntry(
        role: 'assistant',
        text:
            '🛡️ **CrowdShield AI Copilot Initialized.**\n\n'
            'I am connected to your live venue telemetry. I monitor crowd densities, bottleneck cells, flow vectors, and risk trends in real-time.\n\n'
            'Ask me any question or tap a quick action below to assess risks and optimize crowd movement.',
      ),
    );
  }

  Future<void> _checkAiStatus() async {
    final status = await _api.getAiStatus();
    if (mounted) {
      setState(() {
        _hasGroqKey = status['has_groq_key'] == true;
        _modelName = (status['model'] as String?) ?? _modelName;
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String messageText) async {
    final trimmed = messageText.trim();
    if (trimmed.isEmpty || _isLoading) return;

    _textController.clear();
    setState(() {
      _messages.add(ChatEntry(role: 'user', text: trimmed));
      _isLoading = true;
    });
    _scrollToBottom();

    // Prepare recent history for multi-turn context
    final history = _messages
        .where((m) => !m.isError)
        .map((m) => m.toApiMap())
        .toList();

    // Remove the last added message since sendChatMessage sends it as the main query
    if (history.isNotEmpty) {
      history.removeLast();
    }

    try {
      final result = await _api.sendChatMessage(
        message: trimmed,
        history: history,
      );

      final reply = result['response'] as String? ?? 'No response received.';
      final hasKey = result['has_groq_key'] == true;

      if (mounted) {
        setState(() {
          _hasGroqKey = hasKey;
          _messages.add(ChatEntry(role: 'assistant', text: reply));
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            ChatEntry(
              role: 'assistant',
              text: '⚠️ **Communication Error**: Unable to reach AI Copilot backend ($e).\n\nEnsure your backend server is running on `localhost:8000`.',
              isError: true,
            ),
          );
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 440,
      decoration: BoxDecoration(
        color: CS.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CS.border.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: CS.accent.withValues(alpha: 0.08),
            blurRadius: 20,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Header ──
          _buildHeader(),
          // ── Quick Prompts ──
          _buildQuickPromptBar(),
          const Divider(height: 1, color: CS.border),
          // ── Chat Messages ──
          Expanded(child: _buildMessageList()),
          // ── Input Bar ──
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: CS.bgSurface.withValues(alpha: 0.7),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: const Border(bottom: BorderSide(color: CS.border)),
      ),
      child: Row(
        children: [
          // Glowing AI Icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: CS.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: CS.accent.withValues(alpha: 0.4)),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: CS.accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  children: [
                    Text(
                      'AI SAFETY COPILOT',
                      style: TextStyle(
                        color: CS.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _hasGroqKey ? CS.riskLow : CS.riskMedium,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _hasGroqKey ? 'Groq ($_modelName) Active' : 'Fallback Mode (Add key in .env)',
                      style: TextStyle(
                        color: _hasGroqKey ? CS.textSecondary : CS.riskMedium,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Clear button
          IconButton(
            icon: const Icon(Icons.cleaning_services_rounded, color: CS.textMuted, size: 18),
            tooltip: 'Clear Chat History',
            onPressed: () {
              setState(() {
                _messages.clear();
                _messages.add(
                  ChatEntry(
                    role: 'assistant',
                    text: '🛡️ **Chat cleared.** Ready for new instructions.',
                  ),
                );
              });
            },
          ),
          if (widget.onClose != null)
            IconButton(
              icon: const Icon(Icons.close_rounded, color: CS.textSecondary, size: 20),
              tooltip: 'Close Copilot',
              onPressed: widget.onClose,
            ),
        ],
      ),
    );
  }

  Widget _buildQuickPromptBar() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _quickPrompts.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final prompt = _quickPrompts[index];
          return InkWell(
            onTap: () => _sendMessage(prompt),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: CS.bgSurface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: CS.accent.withValues(alpha: 0.2)),
              ),
              alignment: Alignment.center,
              child: Text(
                prompt,
                style: const TextStyle(
                  color: CS.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return _buildLoadingBubble();
        }
        final msg = _messages[index];
        final isUser = msg.role == 'user';
        return _buildMessageBubble(msg, isUser);
      },
    );
  }

  Widget _buildMessageBubble(ChatEntry msg, bool isUser) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: msg.isError
                    ? CS.riskHigh.withValues(alpha: 0.15)
                    : CS.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: msg.isError
                      ? CS.riskHigh.withValues(alpha: 0.4)
                      : CS.accent.withValues(alpha: 0.3),
                ),
              ),
              child: Icon(
                msg.isError ? Icons.error_outline_rounded : Icons.shield_rounded,
                color: msg.isError ? CS.riskHigh : CS.accent,
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isUser
                    ? CS.accent.withValues(alpha: 0.14)
                    : CS.bgSurface.withValues(alpha: 0.7),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isUser ? 14 : 2),
                  bottomRight: Radius.circular(isUser ? 2 : 14),
                ),
                border: Border.all(
                  color: isUser
                      ? CS.accent.withValues(alpha: 0.4)
                      : CS.border.withValues(alpha: 0.8),
                ),
              ),
              child: SelectableText(
                msg.text,
                style: TextStyle(
                  color: isUser ? CS.textPrimary : CS.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: CS.bgSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: CS.border),
              ),
              child: const Icon(Icons.person_rounded, color: CS.textSecondary, size: 16),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingBubble() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: CS.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: CS.accent.withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.shield_rounded, color: CS.accent, size: 16),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: CS.bgSurface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: CS.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: CS.accent.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Analyzing live telemetry with Groq...',
                  style: TextStyle(color: CS.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CS.bgSurface.withValues(alpha: 0.8),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        border: const Border(top: BorderSide(color: CS.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              focusNode: _focusNode,
              textInputAction: TextInputAction.send,
              onSubmitted: _sendMessage,
              style: const TextStyle(color: CS.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Ask Copilot for safety orders, bottleneck analysis...',
                hintStyle: const TextStyle(color: CS.textMuted, fontSize: 12),
                filled: true,
                fillColor: CS.bgCard,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: CS.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: CS.accent, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: _isLoading ? null : () => _sendMessage(_textController.text),
            icon: const Icon(Icons.send_rounded, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: CS.accent,
              foregroundColor: CS.bg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}

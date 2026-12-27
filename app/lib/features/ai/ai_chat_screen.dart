import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/top_toast_service.dart';
import '../../core/services/haptic_service.dart';
import '../../shared/models/models.dart';
import '../auth/auth_provider.dart';
import 'ai_provider.dart';

class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(aiMessagesProvider.notifier).loadHistory();
      _scrollToBottom(jump: true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 50), () {
        if (!mounted || !_scrollController.hasClients) return;
        final target = _scrollController.position.maxScrollExtent;
        if (jump) {
          _scrollController.jumpTo(target);
        } else {
          _scrollController.animateTo(
            target,
            duration: 280.ms,
            curve: Curves.easeOutCubic,
          );
        }
      });
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || ref.read(aiLoadingProvider)) return;

    _controller.clear();
    FocusScope.of(context).unfocus();
    final user = ref.read(userModelProvider);
    final model = user?.settings.aiModel ?? 'openrouter/free';

    _scrollToBottom();
    await ref.read(aiMessagesProvider.notifier).sendMessage(text, model);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(aiMessagesProvider);
    final isSending = ref.watch(aiLoadingProvider);

    ref.listen<List<ChatMessage>>(aiMessagesProvider, (_, __) => _scrollToBottom());
    ref.listen<bool>(aiLoadingProvider, (_, __) => _scrollToBottom());

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Health AI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Powered by OpenRouter', style: TextStyle(fontSize: 11, color: AppColors.onSurfaceDark)),
              ],
            ),
          ],
        ),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_rounded),
              tooltip: 'Clear Chat',
              onPressed: () => _confirmClearChat(context),
            ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _showInfoDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? _EmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + (isSending ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == messages.length) {
                        return _TypingIndicator();
                      }
                      return _ChatBubble(message: messages[i])
                          .animate()
                          .fadeIn(duration: 300.ms)
                          .slideY(begin: 0.2, end: 0);
                    },
                  ),
          ),
          _InputBar(
            controller: _controller,
            onSend: _send,
            isLoading: isSending,
          ),
        ],
      ),
    );
  }

  void _confirmClearChat(BuildContext context) {
    HapticService.selectionClick(ref);
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: AppColors.sosRed, size: 24),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Clear AI Chat?',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: const Text(
          'This will permanently delete your AI chat history from both the cloud database and this device.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.sosRed),
            onPressed: () async {
              Navigator.of(dlgCtx).pop();
              final cloudOk = await ref.read(aiMessagesProvider.notifier).clearCloudAndLocal();
              if (context.mounted) {
                TopToast.show(
                  context,
                  title: 'Chat Cleared',
                  message: cloudOk
                      ? 'AI chat history deleted from cloud & device.'
                      : 'Local chat cleared (cloud delete skipped while offline).',
                  type: TopToastType.success,
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showInfoDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('About Health AI', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
              onPressed: () => Navigator.of(dialogCtx).pop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        content: const Text(
          'Your AI assistant uses your health data and profile to provide personalized suggestions.\n\nAdd your OpenRouter API key in Settings → OpenRouter API Config to enable the AI.',
          style: TextStyle(color: Colors.white70, height: 1.4),
        ),
      ),

    );
  }
}

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;
  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: isUser ? AppColors.primaryGradient : null,
                color: isUser ? null : AppColors.cardDark,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: isUser ? const Radius.circular(18) : const Radius.circular(4),
                  bottomRight: isUser ? const Radius.circular(4) : const Radius.circular(18),
                ),
                border: isUser ? null : Border.all(color: Colors.white10),
              ),
              child: isUser
                  ? Text(
                      message.content,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    )
                  : _FormattedAiText(content: message.content),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primaryContainer,
              child: const Icon(Icons.person_rounded, size: 18, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }
}

class _FormattedAiText extends StatelessWidget {
  final String content;
  const _FormattedAiText({required this.content});

  @override
  Widget build(BuildContext context) {
    final lines = content.split('\n');
    final widgets = <Widget>[];

    int i = 0;
    while (i < lines.length) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        widgets.add(const SizedBox(height: 6));
        i++;
        continue;
      }

      // Markdown table block: consecutive lines starting with '|'
      if (line.startsWith('|') && line.contains('|')) {
        final tableLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          tableLines.add(lines[i].trim());
          i++;
        }
        final tableWidget = _buildTable(tableLines);
        if (tableWidget != null) {
          widgets.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: tableWidget,
          ));
        }
        continue;
      }

      // Skip horizontal rules like --- or ***
      if (RegExp(r'^[-*_]{3,}$').hasMatch(line)) {
        widgets.add(const Divider(height: 14, color: Colors.white12));
        i++;
        continue;
      }

      // Headings (#, ##, ###)
      final headingMatch = RegExp(r'^#{1,4}\s+(.*)$').firstMatch(line);
      if (headingMatch != null) {
        final headingText = headingMatch.group(1)!.replaceAll('**', '');
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 3),
          child: Text(
            headingText,
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ));
        i++;
        continue;
      }

      // Numbered list items (1. , 2. )
      final numberedMatch = RegExp(r'^(\d+\.)\s+(.*)$').firstMatch(line);
      if (numberedMatch != null) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${numberedMatch.group(1)!} ',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Expanded(child: _buildRichLine(numberedMatch.group(2)!)),
            ],
          ),
        ));
        i++;
        continue;
      }

      // Bullet list items (* or -)
      final bulletMatch = RegExp(r'^[\*\-]\s+(.*)$').firstMatch(line);
      if (bulletMatch != null) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '•  ',
                style: TextStyle(color: AppColors.primary, fontSize: 15, fontWeight: FontWeight.w700),
              ),
              Expanded(child: _buildRichLine(bulletMatch.group(1)!)),
            ],
          ),
        ));
        i++;
        continue;
      }

      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: _buildRichLine(line),
      ));
      i++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  Widget? _buildTable(List<String> rawLines) {
    final rows = <List<String>>[];
    for (final raw in rawLines) {
      // Skip separator row like |---|---|
      if (RegExp(r'^\|[\s\-:|]+\|$').hasMatch(raw)) continue;
      final cells = raw
          .split('|')
          .where((c) => c.trim().isNotEmpty)
          .map((c) => c.trim().replaceAll('**', ''))
          .toList();
      if (cells.isNotEmpty) rows.add(cells);
    }
    if (rows.isEmpty) return null;

    final colCount = rows.map((r) => r.length).reduce(math.max);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceDark,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.symmetric(
            inside: const BorderSide(color: Colors.white10),
          ),
          children: rows.asMap().entries.map((entry) {
            final isHeader = entry.key == 0;
            final cells = List<String>.from(entry.value);
            while (cells.length < colCount) {
              cells.add('');
            }
            return TableRow(
              decoration: isHeader
                  ? BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                    )
                  : null,
              children: cells
                  .map((cell) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Text(
                          cell,
                          style: TextStyle(
                            color: isHeader ? AppColors.primary : Colors.white.withValues(alpha: 0.9),
                            fontSize: 12.5,
                            fontWeight: isHeader ? FontWeight.w700 : FontWeight.w400,
                            height: 1.35,
                          ),
                        ),
                      ))
                  .toList(),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildRichLine(String text) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*');
    int lastEnd = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      if (match.group(1) != null) {
        spans.add(TextSpan(
          text: match.group(1),
          style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ));
      } else if (match.group(2) != null) {
        spans.add(TextSpan(
          text: match.group(2),
          style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.white),
        ));
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.92),
          fontSize: 15,
          height: 1.42,
        ),
        children: spans,
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.cardDark,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
              border: Border.all(color: Colors.white10),
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, __) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (i) {
                    final phase = (_controller.value * 2 * math.pi) - (i * 0.9);
                    final offsetY = -5.0 * math.max(0.0, math.sin(phase));
                    final opacity = 0.45 + 0.55 * math.max(0.0, math.sin(phase));
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Transform.translate(
                        offset: Offset(0, offsetY),
                        child: Opacity(
                          opacity: opacity,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isLoading;

  const _InputBar({required this.controller, required this.onSend, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.06))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              maxLines: null,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: 'Ask about your health...',
                hintStyle: TextStyle(color: Colors.white38),
                filled: true,
                fillColor: AppColors.cardDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: isLoading ? null : onSend,
            child: AnimatedContainer(
              duration: 200.ms,
              width: 48, height: 48,
              decoration: BoxDecoration(
                gradient: isLoading ? null : AppColors.primaryGradient,
                color: isLoading ? Colors.white12 : null,
                shape: BoxShape.circle,
              ),
              child: isLoading
                  ? const Center(child: SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white30)))
                  : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 30)],
            ),
            child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 40),
          ).animate().scale().fadeIn(),
          const SizedBox(height: 20),
          Text('Your Health AI', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          Text('Ask me anything about your health!\nI use your data to give personalized advice.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.onSurfaceDark, height: 1.5)),
          const SizedBox(height: 32),
          ...[
            '📊 Analyze my heart rate trend',
            '🚶 How many steps should I take?',
            '💊 Tips for managing my BP',
          ].map((hint) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white10),
              ),
              child: Text(hint, style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 13)),
            ),
          )),
        ],
      ),
    );
  }
}

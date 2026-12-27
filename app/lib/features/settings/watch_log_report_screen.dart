import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/haptic_service.dart';
import '../../core/services/top_toast_service.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_ui_components.dart';
import '../home/health_provider.dart';
import '../watch/watch_log_provider.dart';
import '../watch/watch_provider.dart';

class WatchLogReportScreen extends ConsumerWidget {
  const WatchLogReportScreen({super.key});

  static const String _developerEmail = 'rupambairagya08@gmail.com';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(watchBleLogsProvider);
    final watchState = ref.watch(watchProvider);
    final health = ref.watch(healthProvider);
    final isConnected = ref.watch(watchConnectedProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: const Text('Watch Log Report', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Copy Logs',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () {
              final report = ref.read(watchBleLogsProvider.notifier).buildDeveloperReport(
                    watchState: watchState,
                    health: health,
                  );
              Clipboard.setData(ClipboardData(text: report));
              HapticService.lightImpact(ref);
              TopToast.show(
                context,
                title: 'Copied!',
                message: 'Full watch log report copied to clipboard.',
                type: TopToastType.success,
              );
            },
          ),
          IconButton(
            tooltip: 'Clear Logs',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () {
              ref.read(watchBleLogsProvider.notifier).clear();
              HapticService.selectionClick(ref);
              TopToast.show(
                context,
                title: 'Logs Cleared',
                message: 'Watch log buffer cleared.',
                type: TopToastType.info,
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppCard(
              borderColor: isConnected
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : AppColors.borderSubtle,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.watch_rounded,
                        color: isConnected ? AppColors.primary : AppColors.textMuted,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          watchState.deviceName ?? 'No Watch Connected',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      AppStatusBadge(
                        label: isConnected ? 'LIVE' : 'OFFLINE',
                        color: isConnected ? AppColors.success : AppColors.textMuted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Brand: ${watchState.selectedBrandProfile?.brandName ?? "Auto"} • '
                    'Protocol: ${watchState.protocol.name} • '
                    'Captured: ${logs.length} packets',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Share this raw BLE data with the developer so your exact watch config can be added or fixed.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: logs.isEmpty
                  ? const Center(
                      child: Text(
                        'No watch logs captured yet.\nConnect your smartwatch to record raw GATT UUIDs & hex packets.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.5),
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      itemCount: logs.length,
                      itemBuilder: (context, index) {
                        final entry = logs[logs.length - 1 - index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: SelectableText(
                            entry.formatLine(),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              height: 1.35,
                              color: _colorForType(entry.type),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _emailDeveloper(context, ref),
                      icon: const Icon(Icons.email_rounded, size: 18),
                      label: const Text('Email Developer'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _shareViaApps(ref),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Share / WhatsApp'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _colorForType(WatchLogType type) {
    switch (type) {
      case WatchLogType.rx:
        return AppColors.success;
      case WatchLogType.tx:
        return AppColors.info;
      case WatchLogType.gatt:
        return AppColors.spo2Color;
      case WatchLogType.error:
        return AppColors.error;
      case WatchLogType.info:
        return AppColors.textSecondary;
    }
  }

  Future<void> _emailDeveloper(BuildContext context, WidgetRef ref) async {
    HapticService.mediumImpact(ref);
    final watchState = ref.read(watchProvider);
    final health = ref.read(healthProvider);
    final report = ref.read(watchBleLogsProvider.notifier).buildDeveloperReport(
          watchState: watchState,
          health: health,
        );

    final subject = Uri.encodeComponent(
      'Wrist Rx Watch Log Report — ${watchState.deviceName ?? "Smartwatch"}',
    );
    // Keep mailto body within safe URI length; fall back to Share Sheet if too long or no email app
    final truncatedBody = report.length > 6000
        ? '${report.substring(0, 6000)}\n\n... [Truncated for email URI; use Share/WhatsApp for full log]'
        : report;
    final body = Uri.encodeComponent(truncatedBody);
    final mailUri = Uri.parse('mailto:$_developerEmail?subject=$subject&body=$body');

    bool launched = false;
    try {
      launched = await launchUrl(mailUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched) {
      if (context.mounted) {
        TopToast.show(
          context,
          title: 'Opening Share Sheet',
          message: 'No email app found — choose WhatsApp or another app to send to $_developerEmail.',
          type: TopToastType.info,
        );
      }
      await Share.share(
        'Send to Developer ($_developerEmail):\n\n$report',
        subject: 'Wrist Rx Watch Log Report',
      );
    }
  }

  Future<void> _shareViaApps(WidgetRef ref) async {
    HapticService.selectionClick(ref);
    final watchState = ref.read(watchProvider);
    final health = ref.read(healthProvider);
    final report = ref.read(watchBleLogsProvider.notifier).buildDeveloperReport(
          watchState: watchState,
          health: health,
        );
    await Share.share(
      'Wrist Rx Developer Log ($_developerEmail):\n\n$report',
      subject: 'Wrist Rx Watch Log Report — ${watchState.deviceName ?? "Smartwatch"}',
    );
  }
}

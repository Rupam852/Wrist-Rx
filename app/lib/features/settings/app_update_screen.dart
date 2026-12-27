import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/haptic_service.dart';
import '../../core/services/top_toast_service.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_ui_components.dart';
import 'app_update_provider.dart';

class AppUpdateScreen extends ConsumerWidget {
  const AppUpdateScreen({super.key});

  Future<void> _openDownloadInBrowser(BuildContext context, WidgetRef ref, String url) async {
    if (url.isEmpty) {
      TopToast.show(
        context,
        title: 'Download Link Missing',
        message: 'No download URL returned by update server.',
        type: TopToastType.error,
      );
      return;
    }
    HapticService.mediumImpact(ref);
    final uri = Uri.parse(url);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      TopToast.show(
        context,
        title: 'Could Not Open Browser',
        message: 'Please open $url manually.',
        type: TopToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(appUpdateProvider);
    final info = updateState.latestInfo;
    final hasUpdate = updateState.hasUpdate;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: const Text('App Updates', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Current vs Latest Version Card ───────────────────────
          AppCard(
            borderColor: hasUpdate
                ? AppColors.sosRed.withValues(alpha: 0.5)
                : AppColors.primary.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (hasUpdate ? AppColors.sosRed : AppColors.primary)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        hasUpdate ? Icons.system_update_rounded : Icons.verified_rounded,
                        color: hasUpdate ? AppColors.sosRed : AppColors.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                hasUpdate ? 'New Update Available!' : 'App is Up to Date',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (hasUpdate) ...[
                                const SizedBox(width: 8),
                                const AppStatusBadge(label: 'NEW', color: AppColors.sosRed),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Installed: v$currentAppVersion'
                            '${info != null ? '  •  Latest: ${info.version}' : ''}',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (hasUpdate && info != null) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "What's New",
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (info.formattedSize.isNotEmpty)
                        AppStatusBadge(label: info.formattedSize, color: AppColors.info),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      info.description.isNotEmpty
                          ? info.description
                          : 'Bug fixes, performance improvements, and latest smartwatch protocol updates.',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      onPressed: () => _openDownloadInBrowser(
                        context,
                        ref,
                        info.webUrl.isNotEmpty ? info.webUrl : info.downloadUrl,
                      ),
                      icon: const Icon(Icons.open_in_browser_rounded, size: 20),
                      label: Text(
                        'Download ${info.version} in Chrome',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ),
                ],

                if (updateState.error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    updateState.error!,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Auto-Check Toggle ────────────────────────────────────
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-Check for Updates',
                style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
              ),
              subtitle: const Text(
                'Automatically check when you open the app',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              value: updateState.autoCheckEnabled,
              activeThumbColor: AppColors.primary,
              onChanged: (val) {
                HapticService.selectionClick(ref);
                ref.read(appUpdateProvider.notifier).setAutoCheck(val);
              },
            ),
          ),

          const SizedBox(height: 16),

          // ── Manual Check Button ──────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: updateState.isChecking
                  ? null
                  : () async {
                      HapticService.selectionClick(ref);
                      await ref.read(appUpdateProvider.notifier).checkForUpdate();
                      if (context.mounted) {
                        final st = ref.read(appUpdateProvider);
                        if (st.error == null) {
                          TopToast.show(
                            context,
                            title: st.hasUpdate ? 'Update Found!' : 'Up to Date',
                            message: st.hasUpdate
                                ? 'Version ${st.latestInfo?.version ?? ""} is available to download.'
                                : 'You already have the latest version (v$currentAppVersion).',
                            type: st.hasUpdate ? TopToastType.info : TopToastType.success,
                          );
                        }
                      }
                    },
              icon: updateState.isChecking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.refresh_rounded, size: 20),
              label: Text(
                updateState.isChecking ? 'Checking...' : 'Check for Updates Now',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_ui_components.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/api_service.dart';
import '../../core/services/top_toast_service.dart';
import '../../core/services/haptic_service.dart';
import '../../core/constants/api_constants.dart';
import '../../shared/models/models.dart';
import '../auth/auth_provider.dart';
import '../home/health_provider.dart';
import '../ai/ai_provider.dart';
import 'hardware_diagnostics_screen.dart';
import 'app_update_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _apiKeyController = TextEditingController();
  bool _apiKeyObscured = true;
  bool _isSavingKey = false;
  bool _isCleaningData = false;
  String _selectedModel = 'openrouter/free';
  bool _isLoadingKey = true;
  bool? _syncCloudValue;

  // Verified live OpenRouter models (tested with OpenRouter API)
  final _models = const [
    (
      id: 'openrouter/free',
      name: 'Auto Free Router',
      subtitle: 'Automatically picks the fastest live free model',
      badge: 'RECOMMENDED',
      color: AppColors.primary,
    ),
    (
      id: 'nvidia/nemotron-3.5-lightning:free',
      name: 'NVIDIA Nemotron 3.5 Lightning',
      subtitle: 'Low-latency fast health Q&A & insights',
      badge: 'FAST',
      color: AppColors.success,
    ),
    (
      id: 'liquid/lfm-3-1.7b:free',
      name: 'LiquidAI LFM3 1.7B',
      subtitle: 'Ultra-lightweight instant response model',
      badge: 'LIGHT',
      color: AppColors.spo2Color,
    ),
    (
      id: 'prime-intellect/intellect-4:free',
      name: 'Prime Intellect INTELLECT-4',
      subtitle: 'Structured reasoning & wellness analysis',
      badge: 'REASONING',
      color: AppColors.info,
    ),
    (
      id: 'google/gemma-4-31b-it:free',
      name: 'Google Gemma 4 31B',
      subtitle: 'High-capacity open model (with auto-fallback)',
      badge: 'FREE',
      color: AppColors.gpsColor,
    ),
    (
      id: 'custom',
      name: 'Custom OpenRouter Model',
      subtitle: 'Enter any OpenRouter model ID manually',
      badge: 'CUSTOM',
      color: AppColors.textSecondary,
    ),
  ];

  final _customModelController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadKey();
    _loadSyncCloudSetting();
    final user = ref.read(userModelProvider);
    final savedModel = user?.settings.aiModel ?? 'openrouter/free';
    final knownIds = _models.map((e) => e.id).toSet();
    if (savedModel == 'auto' || savedModel.startsWith('gemini')) {
      _selectedModel = 'openrouter/free';
    } else if (knownIds.contains(savedModel)) {
      _selectedModel = savedModel;
    } else if (savedModel.isNotEmpty) {
      _selectedModel = 'custom';
      _customModelController.text = savedModel;
    }
  }

  void _showModelPickerSheet() {
    HapticService.selectionClick(ref);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select OpenRouter Model',
                          style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Tap a model to use for Health AI chat',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _models.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final m = _models[idx];
                    final isSelected = _selectedModel == m.id;
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticService.selectionClick(ref);
                          setState(() => _selectedModel = m.id);
                          Navigator.of(sheetCtx).pop();
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.14)
                                : AppColors.cardDark,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? AppColors.primary : AppColors.borderSubtle,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            m.name,
                                            style: const TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        AppStatusBadge(label: m.badge, color: m.color),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      m.subtitle,
                                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                    ),
                                    if (m.id != 'custom') ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        m.id,
                                        style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(
                                isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: isSelected ? AppColors.primary : AppColors.textMuted,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadSyncCloudSetting() async {
    final val = await StorageService.getSetting<bool>('syncCloud');
    if (val != null && mounted) {
      setState(() {
        _syncCloudValue = val;
      });
    }
  }

  Future<void> _loadKey() async {
    final key = await StorageService.getApiKey();
    if (mounted) {
      setState(() {
        if (key != null) _apiKeyController.text = key;
        _isLoadingKey = false;
      });
    }
  }

  Future<void> _saveApiKey() async {
    setState(() => _isSavingKey = true);
    await StorageService.saveApiKey(_apiKeyController.text.trim());
    // Also save model to backend
    final user = ref.read(userModelProvider);
    if (user != null) {
      final modelToSave = _selectedModel == 'custom'
          ? (_customModelController.text.trim().isNotEmpty
              ? _customModelController.text.trim()
              : 'openrouter/free')
          : _selectedModel;
      final newSettings = user.settings.copyWith(
        aiProvider: 'openrouter',
        aiModel: modelToSave,
      );
      await ref.read(userModelProvider.notifier).updateSettings(newSettings);
    }
    setState(() => _isSavingKey = false);
    if (mounted) {
      TopToast.show(
        context,
        title: 'OpenRouter Config Saved!',
        message: 'OpenRouter API key & model stored securely on your device.',
        type: TopToastType.success,
      );
    }
  }

  Future<void> _updateToggle(String key, bool value) async {
    HapticService.selectionClick(ref);

    if (key == 'syncCloud') {
      setState(() {
        _syncCloudValue = value;
      });
      await StorageService.saveSetting('syncCloud', value);
    }

    final user = ref.read(userModelProvider);
    if (user != null) {
      UserSettings newSettings;
      switch (key) {
        case 'haptic':
          newSettings = user.settings.copyWith(haptic: value);
          if (value) HapticService.mediumImpact(ref);
          break;
        case 'syncCloud':
          newSettings = user.settings.copyWith(syncCloud: value);
          break;
        default:
          return;
      }
      await ref.read(userModelProvider.notifier).updateSettings(newSettings);
    }
  }


  void _confirmCleanData(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 26),
                SizedBox(width: 8),
                Text('Wipe All Local Data?', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
              onPressed: () => Navigator.pop(ctx),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to clean all your local health metrics, steps, location data, and AI chat history from this device?\n\nThis action cannot be undone and resets the app state like a brand new installation.',
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.redAccent,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                setState(() => _isCleaningData = true);
                try {
                  final uid = FirebaseAuth.instance.currentUser?.uid;
                  if (uid != null) {
                    final api = ApiService();
                    await api.delete(ApiConstants.cleanHealthData(uid));
                  }
                  ref.read(healthProvider.notifier).reset();
                  ref.read(aiMessagesProvider.notifier).clear();
                  if (mounted) {
                    TopToast.show(
                      context,
                      title: 'Data Cleaned!',
                      message: 'All local health metrics, steps, & AI chat history wiped successfully.',
                      type: TopToastType.success,
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    TopToast.show(
                      context,
                      title: 'Clean Failed',
                      message: 'Error cleaning data: $e',
                      type: TopToastType.error,
                    );
                  }
                } finally {
                  if (mounted) setState(() => _isCleaningData = false);
                }
              },
              child: const Text('Yes, Clean All Data', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdaterCard(BuildContext context, AppUpdateState updateState) {
    final hasUpdate = updateState.hasUpdate;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasUpdate
              ? AppColors.sosRed.withValues(alpha: 0.55)
              : AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (hasUpdate ? AppColors.sosRed : AppColors.primary)
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.system_update_rounded,
                color: hasUpdate ? AppColors.sosRed : AppColors.primary,
                size: 24,
              ),
            ),
            if (hasUpdate)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: AppColors.sosRed,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.cardDark, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            const Text(
              'App Updater',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            if (hasUpdate) ...[
              const SizedBox(width: 8),
              const AppStatusBadge(label: 'UPDATE AVAILABLE', color: AppColors.sosRed),
            ],
          ],
        ),
        subtitle: Text(
          hasUpdate
              ? 'Version ${updateState.latestInfo?.version ?? ""} is ready to download'
              : 'Current version: v$currentAppVersion • Auto-check ${updateState.autoCheckEnabled ? "ON" : "OFF"}',
          style: TextStyle(
            color: hasUpdate ? Colors.white70 : Colors.white60,
            fontSize: 12,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
        onTap: () => context.push('/app-update'),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider);
    final settings = user?.settings ?? UserSettings();
    final updateState = ref.watch(appUpdateProvider);
    final hasUpdate = updateState.hasUpdate;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Update Alert Banner (Top priority ONLY when update is available)
          if (hasUpdate) ...[
            _buildUpdaterCard(context, updateState),
            const SizedBox(height: 24),
          ],

          // 2. Safety & Health (Grouped)
          _SectionHeader('Safety & Health'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.sosRed.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.emergency_rounded, color: AppColors.sosRed, size: 24),
                  ),
                  title: const Text(
                    'SOS Emergency Configuration',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: Text(
                    user?.settings.emergencyContacts.isNotEmpty == true
                        ? 'Mode: ${user?.settings.sosMethod == "whatsapp" ? "WhatsApp Direct" : "Default Messages App"} • ${user?.settings.emergencyContacts.length} Contact(s)'
                        : 'Configure dispatch mode & add emergency contacts',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  onTap: () => context.push('/sos-settings'),
                ),
                const Divider(height: 1, indent: 68, color: AppColors.borderSubtle),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.medication_rounded, color: AppColors.primary, size: 24),
                  ),
                  title: const Text(
                    'Medicine Reminder',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Set medicine reminders — watch vibrates at reminder time',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  onTap: () => context.push('/reminders'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 3. Smartwatch & Diagnostics (Grouped)
          _SectionHeader('Smartwatch & Diagnostics'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.build_circle_rounded, color: AppColors.primary, size: 24),
                  ),
                  title: const Text(
                    'Hardware Diagnostics Suite',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Run live BLE RSSI, MTU & sensor tests',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  onTap: () => HardwareDiagnosticsScreen.show(context),
                ),
                const Divider(height: 1, indent: 68, color: AppColors.borderSubtle),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.article_rounded, color: AppColors.info, size: 24),
                  ),
                  title: const Text(
                    'Watch Log Report',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'View raw watch BLE packets & share logs with developer',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  onTap: () => context.push('/watch-logs'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 4. OpenRouter AI Configuration
          _SectionHeader('OpenRouter API Config'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardDark,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.07)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Select OpenRouter Model', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  'Tap below to pick an active OpenRouter model.',
                  style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 11),
                ),
                const SizedBox(height: 12),
                Builder(builder: (context) {
                  final active = _models.firstWhere(
                    (m) => m.id == _selectedModel,
                    orElse: () => _models.first,
                  );
                  return AppCard(
                    onTap: _showModelPickerSheet,
                    backgroundColor: AppColors.surfaceElevated,
                    borderColor: AppColors.primary.withValues(alpha: 0.4),
                    radius: AppRadius.md,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: active.color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.auto_awesome_rounded, color: active.color, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      active.name,
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AppStatusBadge(label: active.badge, color: active.color),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                active.id == 'custom'
                                    ? (_customModelController.text.trim().isNotEmpty
                                        ? _customModelController.text.trim()
                                        : 'Enter custom model ID below')
                                    : active.id,
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.primary, size: 22),
                      ],
                    ),
                  );
                }),
                if (_selectedModel == 'custom') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _customModelController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'e.g. meta-llama/llama-3.3-70b-instruct:free',
                      prefixIcon: Icon(Icons.edit_rounded, color: AppColors.primary),
                      helperText: 'Find model IDs at openrouter.ai/models',
                      helperStyle: TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ),
                ],
                const Divider(height: 24),

                // OpenRouter API Key
                const Text('OpenRouter API Key', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 8),
                Text('Your OpenRouter key is stored securely on this device.',
                  style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 12)),
                const SizedBox(height: 10),
                _isLoadingKey
                    ? const LinearProgressIndicator()
                    : TextField(
                        controller: _apiKeyController,
                        obscureText: _apiKeyObscured,
                        style: const TextStyle(color: Colors.white, fontSize: 13, letterSpacing: 1),
                        decoration: InputDecoration(
                          hintText: 'Paste your OpenRouter API key (sk-or-v1-...)',
                          prefixIcon: const Icon(Icons.key_rounded, color: AppColors.primary),
                          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              icon: Icon(_apiKeyObscured ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                  color: Colors.white30),
                              onPressed: () => setState(() => _apiKeyObscured = !_apiKeyObscured),
                            ),
                            if (_apiKeyController.text.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear_rounded, color: Colors.white30),
                                onPressed: () { _apiKeyController.clear(); StorageService.deleteApiKey(); },
                              ),
                          ]),
                        ),
                      ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _isSavingKey ? null : _saveApiKey,
                    icon: _isSavingKey
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_rounded, size: 18),
                    label: Text(
                      _isSavingKey ? 'Saving...' : 'Save API Key',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 5. App Preferences
          _SectionHeader('App Preferences'),
          _SettingsTile(
            title: 'Haptic Feedback',
            subtitle: 'Vibrate phone on SOS & key health alerts',
            value: settings.haptic,
            onChanged: (v) => _updateToggle('haptic', v),
          ),
          _SettingsTile(
            title: 'Sync on Cloud',
            subtitle: 'Backup profile & emergency contact settings securely',
            value: _syncCloudValue ?? settings.syncCloud,
            onChanged: (v) => _updateToggle('syncCloud', v),
          ),
          const SizedBox(height: 24),

          // 6. App & Info
          _SectionHeader('App & Info'),
          if (!hasUpdate) ...[
            _buildUpdaterCard(context, updateState),
            const SizedBox(height: 12),
          ],
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 22),
              ),
              title: const Text('About Wrist Rx', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
              subtitle: Text('App version, developer info & contributors', style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
              onTap: () => context.push('/about'),
            ),
          ),
          const SizedBox(height: 24),

          // 7. Danger Zone (Data & Storage Management)
          _SectionHeader('Data & Storage Management'),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardDark,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Clean My Local Data & App State',
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Wipes all local health metrics, steps, location, and AI chat history from this device, resetting app state like a fresh install.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Colors.redAccent, width: 1.5),
                      backgroundColor: Colors.redAccent.withOpacity(0.1),
                    ),
                    onPressed: _isCleaningData ? null : () => _confirmCleanData(context),
                    icon: _isCleaningData
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.redAccent))
                        : const Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 20),
                    label: Text(
                      _isCleaningData ? 'Wiping Data...' : 'Clean All My Data',
                      style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

        ],
      ),
    );
  }

  Widget _buildUpdaterCard(BuildContext context, AppUpdateState updateState) {
    final hasUpdate = updateState.hasUpdate;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasUpdate
              ? AppColors.sosRed.withValues(alpha: 0.55)
              : AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (hasUpdate ? AppColors.sosRed : AppColors.primary)
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.system_update_rounded,
                color: hasUpdate ? AppColors.sosRed : AppColors.primary,
                size: 24,
              ),
            ),
            if (hasUpdate)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: AppColors.sosRed,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.cardDark, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            const Text(
              'App Updater',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            if (hasUpdate) ...[
              const SizedBox(width: 8),
              const AppStatusBadge(label: 'UPDATE AVAILABLE', color: AppColors.sosRed),
            ],
          ],
        ),
        subtitle: Text(
          hasUpdate
              ? 'Version ${updateState.latestInfo?.version ?? ""} is ready to download'
              : 'Current version: v$currentAppVersion • Auto-check ${updateState.autoCheckEnabled ? "ON" : "OFF"}',
          style: TextStyle(
            color: hasUpdate ? Colors.white70 : Colors.white60,
            fontSize: 12,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
        onTap: () => context.push('/app-update'),
      ),
    );
  }

  void _showAddContactDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        title: const Text('Add Emergency Contact', style: TextStyle(color: Colors.white)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline_rounded, color: AppColors.primary))),
          const SizedBox(height: 12),
          TextField(controller: phoneCtrl, style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone_outlined, color: AppColors.primary))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final phone = phoneCtrl.text.trim();
              if (name.isEmpty || phone.isEmpty) {
                TopToast.show(
                  context,
                  title: 'Validation Error',
                  message: 'Please enter both name and phone number.',
                  type: TopToastType.error,
                );
                return;
              }
              final user = ref.read(userModelProvider);
              if (user == null) return;
              final contacts = [
                ...user.settings.emergencyContacts,
                EmergencyContact(name: name, phone: phone)
              ];
              await ref.read(userModelProvider.notifier).updateSettings(
                user.settings.copyWith(emergencyContacts: contacts));
              if (mounted) {
                Navigator.pop(context);
                TopToast.show(
                  context,
                  title: 'Contact Saved!',
                  message: 'Emergency contact "$name" added successfully.',
                  type: TopToastType.success,
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdaterCard(BuildContext context, AppUpdateState updateState) {
    final hasUpdate = updateState.hasUpdate;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasUpdate
              ? AppColors.sosRed.withValues(alpha: 0.55)
              : AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (hasUpdate ? AppColors.sosRed : AppColors.primary)
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.system_update_rounded,
                color: hasUpdate ? AppColors.sosRed : AppColors.primary,
                size: 24,
              ),
            ),
            if (hasUpdate)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: AppColors.sosRed,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.cardDark, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            const Text(
              'App Updater',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            if (hasUpdate) ...[
              const SizedBox(width: 8),
              const AppStatusBadge(label: 'UPDATE AVAILABLE', color: AppColors.sosRed),
            ],
          ],
        ),
        subtitle: Text(
          hasUpdate
              ? 'Version ${updateState.latestInfo?.version ?? ""} is ready to download'
              : 'Current version: v$currentAppVersion • Auto-check ${updateState.autoCheckEnabled ? "ON" : "OFF"}',
          style: TextStyle(
            color: hasUpdate ? Colors.white70 : Colors.white60,
            fontSize: 12,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
        onTap: () => context.push('/app-update'),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(
      color: Colors.white, fontWeight: FontWeight.w700)),
  );
}

class _SettingsTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SettingsTile({required this.title, required this.subtitle, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: SwitchListTile(
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 15)),
        subtitle: Text(subtitle, style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 12)),
        value: value,
        onChanged: onChanged,
        activeColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

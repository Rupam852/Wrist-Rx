import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/api_service.dart';
import '../../core/services/top_toast_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/haptic_service.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/health_rules.dart';
import '../../shared/widgets/app_ui_components.dart';
import '../watch/watch_connect_sheet.dart';
import '../watch/watch_details_sheet.dart';
import '../watch/watch_provider.dart';
import '../auth/auth_provider.dart';
import '../reminders/reminder_provider.dart';
import '../settings/app_update_provider.dart';
import 'health_provider.dart';





class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  Timer? _gpsTimer;
  bool _watchLogPromptQueued = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))
      ..repeat(reverse: true);
    _initGpsLocation();

    // Auto refresh GPS location every 2 minutes for real-time monitoring
    _gpsTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      if (mounted) _refreshGpsLocation();
    });
  }

  Future<void> _initGpsLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) {
        return;
      }

      // Step 1: Show LAST KNOWN position instantly
      final lastPos = await Geolocator.getLastKnownPosition();
      if (lastPos != null && mounted) {
        ref.read(healthProvider.notifier).updateFromWatch({
          'coordinates': {'lat': lastPos.latitude, 'lng': lastPos.longitude}
        });
      }

      // Step 2: Get FRESH accurate GPS in background and update
      final freshPos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (mounted) {
        ref.read(healthProvider.notifier).updateFromWatch({
          'coordinates': {'lat': freshPos.latitude, 'lng': freshPos.longitude}
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshGpsLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
        if (mounted) {
          ref.read(healthProvider.notifier).updateFromWatch({
            'coordinates': {'lat': pos.latitude, 'lng': pos.longitude}
          });
        }
      }
    } catch (_) {}
  }


  @override
  void dispose() {
    _gpsTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final health = ref.watch(healthProvider);
    final watchState = ref.watch(watchProvider);
    final isConnected = ref.watch(watchConnectedProvider);
    final isHrSupported = ref.watch(hrSupportedProvider);
    final isBpSupported = ref.watch(bpSupportedProvider);
    final isStepsSupported = ref.watch(stepsSupportedProvider);
    final isSpo2Supported = ref.watch(spo2SupportedProvider);
    final user = ref.watch(userModelProvider);
    final hasAppUpdate = ref.watch(appUpdateProvider.select((s) => s.hasUpdate));

    final watchDisplayName = (watchState.deviceName != null && watchState.deviceName!.isNotEmpty)
        ? watchState.deviceName!
        : 'Smartwatch';

    // Listen for out-of-range watch disconnections to trigger top toast + alert dialog
    ref.listen<String?>(watchOutOfRangeProvider, (previous, deviceName) {
      if (deviceName != null) {
        TopToast.show(
          context,
          title: 'Watch Out of Range',
          message: '$deviceName disconnected because it moved out of range.',
          type: TopToastType.warning,
          duration: const Duration(seconds: 5),
        );

        _showOutOfRangeDisconnectDialog(context, deviceName);

        Future.microtask(() => ref.read(watchOutOfRangeProvider.notifier).state = null);
      }
    });

    // Show one-time developer log contribution prompt after first watch connection
    ref.listen<bool>(watchConnectedProvider, (previous, next) {
      if (next && previous != true) {
        _maybeShowWatchLogPrompt(watchDisplayName);
      }
    });

    // Displays stored calculated data immediately, and updates live when watch calculates new data
    final hasHr = health.heartRate > 0;
    final hasBp = health.systolic > 0 && health.diastolic > 0;
    final hasSpo2 = health.spo2 > 0;
    final hasGps = health.lat != null && health.lng != null;


    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Wrist Rx', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
            Text(
              isConnected ? '$watchDisplayName • Connected' : 'Watch disconnected',
              style: TextStyle(
                fontSize: 11,
                color: isConnected ? Colors.greenAccent : AppColors.onSurfaceDark,
                fontWeight: isConnected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          // Watch Details button (visible when Watch is Connected)
          if (isConnected)
            GestureDetector(
              onTap: () => WatchDetailsSheet.show(context),
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.watch_rounded, color: AppColors.primary, size: 18),
                    const SizedBox(width: 5),
                    Text(
                      watchDisplayName,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.circle, color: Colors.greenAccent, size: 6),
                  ],
                ),
              ),
            ),
          // Settings button (with red dot when an app update is available)
          IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.settings_rounded, color: Colors.white70),
                if (hasAppUpdate)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.sosRed,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.backgroundDark, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
          // Profile avatar
          GestureDetector(
            onTap: () => context.push('/profile'),
            child: Padding(
              padding: const EdgeInsets.only(right: 16, left: 4),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primaryContainer,
                backgroundImage: user?.photoUrl.isNotEmpty == true
                    ? NetworkImage(user!.photoUrl) : null,
                child: user?.photoUrl.isEmpty != false
                    ? const Icon(Icons.person_rounded, color: Colors.white, size: 20)
                    : null,
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.cardDark,
        onRefresh: () async {
          // Refresh GPS location + backend data in parallel
          await Future.wait([
            _refreshGpsLocation(),
            ref.read(healthProvider.notifier).fetchLatestDataFromBackend(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          child: Column(
            children: [
              // Connect Watch Banner (Only shown when Watch is DISCONNECTED)
              if (!isConnected)
                _ConnectWatchBanner().animate().fadeIn().slideY(begin: -0.2),

              if (!isConnected)
                const SizedBox(height: 12),

              // Dashboard Section Divider Line
              AppSectionHeader(
                title: 'Health Metrics',
                trailing: isConnected
                    ? const AppStatusBadge(
                        label: 'LIVE SYNC',
                        color: AppColors.success,
                        icon: Icons.sensors_rounded,
                      )
                    : null,
              ),

              // Metric Cards Grid (4 Core Vitals with real-life clinical status badges)
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: AppSpacing.md,
                mainAxisSpacing: AppSpacing.md,
                childAspectRatio: 0.9,
                children: [
                  // 1. Heart Rate
                  _MetricCard(
                    gradient: AppColors.heartGradient,
                    icon: Icons.favorite_rounded,
                    title: 'Heart Rate',
                    value: (isConnected && !isHrSupported)
                        ? 'N/A'
                        : (hasHr ? health.heartRate.round().toString() : '--'),
                    unit: (isConnected && !isHrSupported) ? 'Not supported' : 'BPM',
                    isPulsing: isConnected && hasHr && isHrSupported,
                    pulseController: _pulseController,
                    smallValue: isConnected && !isHrSupported,
                    status: (isConnected && !isHrSupported)
                        ? const MetricAssessment(label: 'N/A', color: AppColors.textMuted)
                        : HealthRules.heartRateStatus(health.heartRate),
                  ),
                  // 2. Blood Pressure
                  _MetricCard(
                    gradient: AppColors.bpGradient,
                    icon: Icons.bloodtype_rounded,
                    title: 'Blood Pressure',
                    value: (isConnected && !isBpSupported)
                        ? 'N/A'
                        : (hasBp ? '${health.systolic.round()}/${health.diastolic.round()}' : '--/--'),
                    unit: (isConnected && !isBpSupported) ? 'Not supported' : 'mmHg',
                    isPulsing: isConnected && hasBp && isBpSupported,
                    pulseController: _pulseController,
                    smallValue: isConnected && !isBpSupported,
                    status: (isConnected && !isBpSupported)
                        ? const MetricAssessment(label: 'N/A', color: AppColors.textMuted)
                        : HealthRules.bloodPressureStatus(health.systolic, health.diastolic),
                  ),
                  // 3. Steps Pedometer
                  _MetricCard(
                    gradient: AppColors.stepsGradient,
                    icon: Icons.directions_walk_rounded,
                    title: 'Steps Pedometer',
                    value: (isConnected && !isStepsSupported)
                        ? 'N/A'
                        : _formatSteps(health.steps),
                    unit: (isConnected && !isStepsSupported) ? 'Not supported' : 'steps / 10k goal',
                    isPulsing: isConnected && isStepsSupported,
                    pulseController: _pulseController,
                    smallValue: isConnected && !isStepsSupported,
                    status: (isConnected && !isStepsSupported)
                        ? const MetricAssessment(label: 'N/A', color: AppColors.textMuted)
                        : HealthRules.stepsStatus(health.steps),
                  ),
                  // 4. Blood Oxygen (SpO2)
                  _MetricCard(
                    gradient: AppColors.spo2Gradient,
                    icon: Icons.air_rounded,
                    title: 'Blood Oxygen',
                    value: (isConnected && !isSpo2Supported)
                        ? 'N/A'
                        : (hasSpo2 ? '${health.spo2}%' : '--%'),
                    unit: (isConnected && !isSpo2Supported) ? 'Not supported' : 'SpO2',
                    isPulsing: isConnected && hasSpo2 && isSpo2Supported,
                    pulseController: _pulseController,
                    smallValue: isConnected && !isSpo2Supported,
                    status: (isConnected && !isSpo2Supported)
                        ? const MetricAssessment(label: 'N/A', color: AppColors.textMuted)
                        : HealthRules.spo2Status(health.spo2),
                  ),
                ],
              ).animate().fadeIn(delay: 200.ms),

              const SizedBox(height: AppSpacing.md),

              // 5. GPS Location Card (Full-width interactive share card)
              AppCard(
                onTap: () async {
                  await _refreshGpsLocation();
                  if (context.mounted) {
                    final currentHealth = ref.read(healthProvider);
                    if (currentHealth.lat != null && currentHealth.lng != null) {
                      showLocationShareDialog(context, currentHealth.lat!, currentHealth.lng!);
                    } else {
                      TopToast.show(
                        context,
                        title: 'GPS Unavailable',
                        message: 'Enable location permission to view or share coordinates.',
                        type: TopToastType.warning,
                      );
                    }
                  }
                },
                borderColor: AppColors.gpsColor.withOpacity(0.3),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: AppColors.gpsGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.location_on_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'GPS Location',
                            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hasGps
                                ? '${health.lat!.toStringAsFixed(4)}, ${health.lng!.toStringAsFixed(4)} • Tap to share'
                                : 'Acquiring GPS coordinates…',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    AppStatusBadge(
                      label: hasGps ? 'SHARE' : 'WAIT',
                      color: hasGps ? AppColors.gpsColor : AppColors.textMuted,
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 220.ms),

              const SizedBox(height: 20),

              // Medicine Reminder Button
              const _MedicineReminderButton(),

              const SizedBox(height: 14),

              // SOS Button
              _SosButton(),
            ],
          ),
        ),
      ),
    );
  }

  String _formatSteps(int steps) {
    if (steps >= 10000) return '${(steps / 1000).toStringAsFixed(1)}k';
    return steps.toString();
  }

  static void _confirmDisconnectWatch(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        title: const Row(children: [
          Icon(Icons.bluetooth_disabled_rounded, color: Colors.orange),
          SizedBox(width: 10),
          Text('Disconnect Watch?', style: TextStyle(color: Colors.white)),
        ]),
        content: const Text(
          'Are you sure you want to disconnect your smartwatch?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(watchProvider.notifier).disconnect();
              ref.read(watchConnectedProvider.notifier).state = false;
              ref.read(healthProvider.notifier).reset();
              if (context.mounted) {
                TopToast.show(
                  context,
                  title: 'Watch Disconnected',
                  message: 'Smartwatch disconnected successfully.',
                  type: TopToastType.info,
                );
              }
            },
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
  }

  Future<void> _maybeShowWatchLogPrompt(String watchName) async {
    if (_watchLogPromptQueued) return;
    _watchLogPromptQueued = true;

    final alreadyShown = await StorageService.getSetting<bool>('watch_log_prompt_shown') ?? false;
    if (alreadyShown) return;

    // Wait briefly so initial BLE services & telemetry packets are captured
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted || !ref.read(watchConnectedProvider)) return;

    await StorageService.saveSetting('watch_log_prompt_shown', true);
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.article_rounded, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Improve Watch Support',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 20),
              onPressed: () => Navigator.of(dlgCtx).pop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        content: Text(
          'For a better experience and accurate health tracking, please consider contributing by sharing your "$watchName" log report with our developer. This helps us fine-tune support for your exact watch model.',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Not Now', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.of(dlgCtx).pop();
              context.push('/watch-logs');
            },
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Share Log Report', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showOutOfRangeDisconnectDialog(BuildContext context, String deviceName) {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.bluetooth_searching_rounded, color: Colors.amber, size: 28),
            SizedBox(width: 10),
            Text('Device Out of Range', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your smartwatch "$deviceName" was disconnected because it went out of Bluetooth range.',
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'Please bring your watch closer to your phone and tap Reconnect Device below.',
              style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Dismiss', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w600)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.of(dlgCtx).pop();
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const WatchConnectSheet(),
              );
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reconnect Device', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

void showLocationShareDialog(BuildContext context, double lat, double lng) {
    final mapsUrl = 'https://maps.google.com/?q=$lat,$lng';
    showDialog(
      context: context,
      builder: (popCtx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.location_on_rounded, color: AppColors.primary, size: 26),
                SizedBox(width: 8),
                Text('GPS Location Share', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
              onPressed: () => Navigator.of(popCtx).pop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Google Maps Location Link:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.link_rounded, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      mapsUrl,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 18),
                    tooltip: 'Copy Link',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: mapsUrl));
                      TopToast.show(
                        context,
                        title: 'Link Copied',
                        message: 'Google Maps link copied to clipboard!',
                        type: TopToastType.success,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Coordinates: ${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
              style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 12),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.of(popCtx).pop();
                Share.share('🚨 My Emergency GPS Location: $mapsUrl');
              },
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Share Location', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }


class _ConnectWatchBanner extends ConsumerWidget {


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const WatchConnectSheet(),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary.withOpacity(0.15), AppColors.primaryContainer.withOpacity(0.5)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.withOpacity(0.3), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.watch_rounded, color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Connect Your Watch', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                  Text('Tap to connect via Bluetooth', style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.primary, size: 16),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String title;
  final String value;
  final String unit;
  final bool isPulsing;
  final AnimationController pulseController;
  final bool smallValue;
  final MetricAssessment status;

  const _MetricCard({
    required this.gradient, required this.icon, required this.title,
    required this.value, required this.unit, required this.isPulsing,
    required this.pulseController, required this.status, this.smallValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: status.isAbnormal ? status.color.withOpacity(0.4) : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: pulseController,
                builder: (_, child) => Transform.scale(
                  scale: isPulsing ? 1.0 + (pulseController.value * 0.12) : 1.0,
                  child: Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      gradient: gradient,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: isPulsing ? [
                        BoxShadow(
                          color: gradient.colors.first.withOpacity(0.4 + pulseController.value * 0.2),
                          blurRadius: 12,
                          spreadRadius: 2,
                        )
                      ] : [],
                    ),
                    child: Icon(icon, color: Colors.white, size: 20),
                  ),
                ),
              ),
              const Spacer(),
              AppStatusBadge(label: status.label, color: status.color),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: smallValue ? 22 : 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(unit, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _MedicineReminderButton extends ConsumerWidget {
  const _MedicineReminderButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminderState = ref.watch(reminderProvider);
    final count = reminderState.reminders.length;

    return GestureDetector(
      onTap: () {
        HapticService.selectionClick(ref);
        context.push('/reminders');
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cardDark,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.primary.withOpacity(0.3), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.medication_rounded, color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Medicine Reminder',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count > 0
                        ? '$count active • Next: ${reminderState.reminders.first.name} (${HealthRules.nextReminderCountdown(reminderState.reminders.first.timeHour, reminderState.reminders.first.timeMinute)})'
                        : 'Set daily medicine reminders & watch alerts',
                    style: TextStyle(
                      color: count > 0 ? AppColors.primary : AppColors.onSurfaceDark,
                      fontSize: 12,
                      fontWeight: count > 0 ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 16),
          ],
        ),
      ).animate().fadeIn(delay: 250.ms),
    );
  }
}

class _SosButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => _showSosDialog(context, ref),
      child: Container(
        width: double.infinity,
        height: 72,
        decoration: BoxDecoration(
          gradient: AppColors.sosGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.sosRed.withOpacity(0.35),
              blurRadius: 20,
              spreadRadius: 2,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.emergency_rounded, color: Colors.white, size: 28),
            SizedBox(width: 12),
            Text('SOS Emergency', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
          ],
        ),
      ).animate(onPlay: (c) => c.repeat())
        .shimmer(delay: 3.seconds, duration: 1.seconds, color: Colors.white24),
    );
  }

  void _showSosDialog(BuildContext context, WidgetRef ref) {
    int countdown = 3;
    Timer? timer;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setState) {
          timer ??= Timer.periodic(const Duration(seconds: 1), (t) {
            if (!ctx.mounted) {
              t.cancel();
              return;
            }
            HapticService.sosCountdownTick(ref);
            if (countdown > 1) {
              setState(() => countdown--);
            } else {
              t.cancel();
              Navigator.of(dialogCtx).pop();
              _triggerSos(context, ref);
            }
          });

          return AlertDialog(
            backgroundColor: AppColors.cardDark,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(children: [
              Icon(Icons.emergency_rounded, color: AppColors.sosRed, size: 28),
              SizedBox(width: 10),
              Text('SOS Alert', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Sending Emergency Alert in', style: TextStyle(color: AppColors.onSurfaceDark)),
                const SizedBox(height: 12),
                Text('$countdown', style: const TextStyle(color: AppColors.sosRed, fontSize: 64, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text('Emergency contacts & location will be notified.', textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.onSurfaceDark, fontSize: 13)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  timer?.cancel();
                  HapticService.lightImpact(ref);
                  Navigator.of(dialogCtx).pop();
                },
                child: const Text('CANCEL', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _triggerSos(BuildContext context, WidgetRef ref) async {
    // 1. Heavy Haptic Vibration Pattern
    HapticService.sosEmergencyVibrate(ref);


    // 2. Fetch FRESH live GPS location at the exact second SOS is triggered!
    double? lat;
    double? lng;
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
        lat = pos.latitude;
        lng = pos.longitude;
      }
    } catch (_) {}

    // Fallback if high-accuracy position timed out
    if (lat == null || lng == null) {
      try {
        final lastPos = await Geolocator.getLastKnownPosition();
        if (lastPos != null) {
          lat = lastPos.latitude;
          lng = lastPos.longitude;
        }
      } catch (_) {}
    }

    // Always update local health state with the exact fresh coordinates
    if (lat != null && lng != null) {
      ref.read(healthProvider.notifier).updateFromWatch({
        'coordinates': {'lat': lat, 'lng': lng}
      });
    }


    // 3. Post SOS Event to Backend API
    try {
      final api = ApiService();
      await api.post(ApiConstants.sosTrigger, {
        'lat': lat,
        'lng': lng,
        'message': '🚨 EMERGENCY SOS ALERT! I need immediate help!',
      });
    } catch (_) {}

    // 4. Get User Emergency Contacts & Dispatch Alerts
    final user = ref.read(userModelProvider);
    final contacts = user?.settings.emergencyContacts ?? [];
    final savedSosMethod = await StorageService.getSetting<String>('sos_method');
    final sosMethod = savedSosMethod ?? user?.settings.sosMethod ?? 'manual_sms';

    final contactNames = contacts.map((c) => c.name).join(', ');

    final phoneNumbers = contacts.map((c) => c.phone).where((p) => p.isNotEmpty).toList();

    String locationUrl = '';
    if (lat != null && lng != null) {
      locationUrl = ' https://maps.google.com/?q=$lat,$lng';
    }
    final sosMsg = '🚨 EMERGENCY SOS ALERT! I need immediate help! My Location:$locationUrl';

    bool actionDispatched = false;
    int autoSmsCount = 0;

    if (phoneNumbers.isNotEmpty) {
      // Request SMS runtime permission if Automatic Direct SMS mode is selected
      if (sosMethod == 'auto_sms') {
        try {
          var status = await Permission.sms.status;
          if (!status.isGranted) {
            status = await Permission.sms.request();
          }
        } catch (_) {}

        const platform = MethodChannel('com.wristrx.app/sms');
        for (final phone in phoneNumbers) {
          try {
            final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
            if (cleanPhone.isNotEmpty) {
              await platform.invokeMethod('sendDirectSms', {
                'phone': cleanPhone,
                'message': sosMsg,
              });
              autoSmsCount++;
            }
          } catch (_) {}
        }
        if (autoSmsCount > 0) {
          actionDispatched = true;
        }
      }

      // Priority 2: WhatsApp Direct Launch (Only if selected or if auto_sms completely failed)
      if (!actionDispatched && sosMethod == 'whatsapp') {
        for (final phone in phoneNumbers) {
          final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
          final waUri = Uri.parse('https://wa.me/$cleanPhone?text=${Uri.encodeComponent(sosMsg)}');
          try {
            await launchUrl(waUri, mode: LaunchMode.externalApplication);
            actionDispatched = true;
          } catch (_) {}
        }
      }

      // Priority 3: Interactive SMS App (Fallback or if manual_sms selected)
      if (!actionDispatched) {
        final allPhones = phoneNumbers.map((p) => p.replaceAll(RegExp(r'[^\d+]'), '')).where((p) => p.isNotEmpty).join(',');
        final smsUri = Uri(
          scheme: 'sms',
          path: allPhones,
          queryParameters: <String, String>{'body': sosMsg},
        );
        try {
          actionDispatched = await launchUrl(smsUri, mode: LaunchMode.externalApplication);
        } catch (_) {}
      }
    }



    if (context.mounted) {
      showDialog(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          backgroundColor: AppColors.cardDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(children: [
            Icon(
              contacts.isEmpty ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
              color: contacts.isEmpty ? AppColors.warning : AppColors.success,
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                contacts.isEmpty ? 'No Emergency Contacts' : 'SOS Alert Dispatched!',
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contacts.isEmpty
                    ? 'No emergency contacts are configured. Add contacts in Settings → SOS, or call 112 immediately.'
                    : (autoSmsCount > 0
                        ? '🚨 Automatic Emergency SMS sent to $autoSmsCount contact(s) directly from your SIM card!'
                        : '🚨 Emergency alert logged & broadcasted to $contactNames.'),
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),

              if (lat != null && lng != null)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => showLocationShareDialog(context, lat!, lng!),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withOpacity(0.4), width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Location: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.share_rounded, color: AppColors.primary, size: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              if (contacts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('👥 Contacts: $contactNames',
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
                const SizedBox(height: 4),
                Text(actionDispatched ? '📱 Opening Messages/WhatsApp app...' : '⚠️ Please manually alert your contacts.',
                    style: TextStyle(color: actionDispatched ? Colors.greenAccent : Colors.amber, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
              if (contacts.isEmpty) ...[
                const SizedBox(height: 8),
                const Text('⚠️ Note: No emergency contacts configured yet. Add them in Settings → SOS.',
                    style: TextStyle(color: Colors.amber, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            if (contacts.isEmpty)
              TextButton.icon(
                onPressed: () {
                  Navigator.of(dlgCtx).pop();
                  launchUrl(Uri(scheme: 'tel', path: '112'));
                },
                icon: const Icon(Icons.call_rounded, color: AppColors.sosRed, size: 18),
                label: const Text('Call 112', style: TextStyle(color: AppColors.sosRed, fontWeight: FontWeight.w700)),
              ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }
}

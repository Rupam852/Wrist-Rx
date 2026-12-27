import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import '../../core/services/storage_service.dart';

const String currentAppVersion = '1.0.1';
const String appUpdateApiUrl =
    'https://api.neofilestransfer.site/api/version/apk_hn0ygqt4un1ksou';

class AppUpdateInfo {
  final String version;
  final String description;
  final String fileName;
  final int fileSizeBytes;
  final String webUrl;
  final String downloadUrl;

  const AppUpdateInfo({
    required this.version,
    required this.description,
    required this.fileName,
    required this.fileSizeBytes,
    required this.webUrl,
    required this.downloadUrl,
  });

  String get formattedSize {
    if (fileSizeBytes <= 0) return '';
    final mb = fileSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class AppUpdateState {
  final bool isChecking;
  final bool autoCheckEnabled;
  final bool hasUpdate;
  final AppUpdateInfo? latestInfo;
  final String? error;
  final DateTime? lastChecked;

  const AppUpdateState({
    this.isChecking = false,
    this.autoCheckEnabled = true,
    this.hasUpdate = false,
    this.latestInfo,
    this.error,
    this.lastChecked,
  });

  AppUpdateState copyWith({
    bool? isChecking,
    bool? autoCheckEnabled,
    bool? hasUpdate,
    AppUpdateInfo? latestInfo,
    String? error,
    bool clearError = false,
    DateTime? lastChecked,
  }) =>
      AppUpdateState(
        isChecking: isChecking ?? this.isChecking,
        autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
        hasUpdate: hasUpdate ?? this.hasUpdate,
        latestInfo: latestInfo ?? this.latestInfo,
        error: clearError ? null : (error ?? this.error),
        lastChecked: lastChecked ?? this.lastChecked,
      );
}

final appUpdateProvider =
    StateNotifierProvider<AppUpdateNotifier, AppUpdateState>((ref) {
  return AppUpdateNotifier();
});

class AppUpdateNotifier extends StateNotifier<AppUpdateState> {
  static const String _prefKey = 'auto_check_updates';
  static const String _lastNotifiedVersionKey = 'last_notified_update_version';
  static const MethodChannel _notifChannel = MethodChannel('com.wristrx.app/notifications');

  AppUpdateNotifier() : super(const AppUpdateState()) {
    _init();
  }

  Future<void> _init() async {
    final saved = await StorageService.getSetting<bool>(_prefKey);
    final autoCheck = saved ?? true;
    state = state.copyWith(autoCheckEnabled: autoCheck);
    if (autoCheck) {
      await checkForUpdate(silent: true);
    }
  }

  Future<void> setAutoCheck(bool enabled) async {
    state = state.copyWith(autoCheckEnabled: enabled);
    await StorageService.saveSetting(_prefKey, enabled);
    if (enabled && state.latestInfo == null) {
      await checkForUpdate(silent: true);
    }
  }

  Future<void> checkForUpdate({bool silent = false}) async {
    if (state.isChecking) return;
    state = state.copyWith(isChecking: true, clearError: true);

    try {
      final response = await http
          .get(Uri.parse(appUpdateApiUrl))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('Server returned HTTP ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final remoteVersion = (data['version'] ?? '').toString().trim();
      final description = stripMarkdown((data['description'] ?? '').toString());
      final webUrl = (data['web_url'] ?? data['download_url'] ?? '').toString().trim();
      final downloadUrl = (data['download_url'] ?? '').toString().trim();
      final fileName = (data['file_name'] ?? 'Wrist Rx.apk').toString();
      final fileSize = (data['file_size'] is num) ? (data['file_size'] as num).toInt() : 0;

      if (remoteVersion.isEmpty) {
        throw Exception('Invalid version response');
      }

      final info = AppUpdateInfo(
        version: remoteVersion,
        description: description,
        fileName: fileName,
        fileSizeBytes: fileSize,
        webUrl: webUrl,
        downloadUrl: downloadUrl,
      );

      final isNewer = isNewerVersion(remoteVersion, currentAppVersion);
      state = state.copyWith(
        isChecking: false,
        hasUpdate: isNewer,
        latestInfo: info,
        lastChecked: DateTime.now(),
        clearError: true,
      );

      if (isNewer) {
        await _notifyIfNewUpdate(info);
      }
    } catch (e) {
      state = state.copyWith(
        isChecking: false,
        error: silent ? null : 'Could not check for updates: $e',
        lastChecked: DateTime.now(),
      );
    }
  }

  Future<void> _notifyIfNewUpdate(AppUpdateInfo info) async {
    try {
      final lastNotified = await StorageService.getSetting<String>(_lastNotifiedVersionKey);
      if (lastNotified == info.version) return;

      var status = await Permission.notification.status;
      if (!status.isGranted) {
        status = await Permission.notification.request();
      }
      if (!status.isGranted) return;

      final cleanDesc = stripMarkdown(info.description);
      final body = cleanDesc.isNotEmpty
          ? cleanDesc
          : 'Version ${info.version} is ready to download. Tap to update Wrist Rx.';

      await _notifChannel.invokeMethod('showUpdateNotification', {
        'title': 'Wrist Rx ${info.version} Update Available',
        'body': body,
      });
      await StorageService.saveSetting(_lastNotifiedVersionKey, info.version);
    } catch (_) {}
  }

  /// Removes markdown symbols (*, **, ***, #, ##, ###, `, _) for clean plain text.
  static String stripMarkdown(String raw) {
    return raw
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^[\*\-_]{3,}\s*$', multiLine: true), '')
        .replaceAll(RegExp(r'^[\*\-]\s+', multiLine: true), '• ')
        .replaceAll(RegExp(r'[\*_`#]+'), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  /// Compares semantic versions like "v1.0.2" vs "1.0.1".
  static bool isNewerVersion(String remote, String current) {
    List<int> parseParts(String v) {
      final cleaned = v.replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
      return cleaned.split('.').map((p) => int.tryParse(p.trim()) ?? 0).toList();
    }

    final rParts = parseParts(remote);
    final cParts = parseParts(current);
    final maxLen = rParts.length > cParts.length ? rParts.length : cParts.length;

    for (int i = 0; i < maxLen; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return false;
  }
}

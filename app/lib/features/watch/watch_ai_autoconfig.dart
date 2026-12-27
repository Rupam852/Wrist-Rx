import 'dart:convert';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/storage_service.dart';

class DynamicBleRule {
  final String uuidContains;
  final List<int> headerBytes;
  final String metric; // 'hr' | 'spo2' | 'steps' | 'battery'
  final int cmdIndex;
  final int? cmdValue;
  final int valueIndex;
  final int byteCount; // 1 or 2 (little-endian)

  const DynamicBleRule({
    required this.uuidContains,
    required this.headerBytes,
    required this.metric,
    required this.cmdIndex,
    this.cmdValue,
    required this.valueIndex,
    required this.byteCount,
  });

  static List<int> parseHexBytes(String hex) {
    if (hex.trim().isEmpty) return const [];
    return hex
        .trim()
        .split(RegExp(r'\s+'))
        .map((p) => int.tryParse(p, radix: 16))
        .whereType<int>()
        .toList();
  }

  factory DynamicBleRule.fromJson(Map<String, dynamic> json) {
    final cmdHex = (json['cmdValueHex'] ?? '').toString().trim();
    return DynamicBleRule(
      uuidContains: (json['uuidContains'] ?? '').toString().toLowerCase().trim(),
      headerBytes: parseHexBytes((json['headerHex'] ?? '').toString()),
      metric: (json['metric'] ?? '').toString().toLowerCase().trim(),
      cmdIndex: (json['cmdIndex'] is num) ? (json['cmdIndex'] as num).toInt() : -1,
      cmdValue: cmdHex.isNotEmpty ? int.tryParse(cmdHex, radix: 16) : null,
      valueIndex: (json['valueIndex'] is num) ? (json['valueIndex'] as num).toInt() : 0,
      byteCount: (json['byteCount'] == 2) ? 2 : 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'uuidContains': uuidContains,
        'headerHex': headerBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' '),
        'metric': metric,
        'cmdIndex': cmdIndex,
        'cmdValueHex': cmdValue != null ? cmdValue!.toRadixString(16).padLeft(2, '0') : '',
        'valueIndex': valueIndex,
        'byteCount': byteCount,
      };

  int? tryDecode(List<int> bytes, String uuidLower) {
    if (uuidContains.isNotEmpty && !uuidLower.contains(uuidContains)) return null;
    if (headerBytes.isNotEmpty) {
      if (bytes.length < headerBytes.length) return null;
      for (int i = 0; i < headerBytes.length; i++) {
        if (bytes[i] != headerBytes[i]) return null;
      }
    }
    if (cmdIndex >= 0 && cmdValue != null) {
      if (bytes.length <= cmdIndex || bytes[cmdIndex] != cmdValue) return null;
    }
    if (valueIndex < 0 || bytes.length < valueIndex + byteCount) return null;
    if (byteCount == 2) {
      return bytes[valueIndex] | (bytes[valueIndex + 1] << 8);
    }
    return bytes[valueIndex];
  }
}

class WatchAiConfig {
  final List<DynamicBleRule> rules;
  final List<List<int>> txProbes;
  final String summary;

  const WatchAiConfig({
    this.rules = const [],
    this.txProbes = const [],
    this.summary = '',
  });

  factory WatchAiConfig.fromJson(Map<String, dynamic> json) {
    final rawRules = (json['rules'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(DynamicBleRule.fromJson)
        .where((r) => r.metric.isNotEmpty)
        .toList();
    final rawProbes = (json['txProbesHex'] as List? ?? [])
        .map((e) => DynamicBleRule.parseHexBytes(e.toString()))
        .where((p) => p.isNotEmpty)
        .toList();
    return WatchAiConfig(
      rules: rawRules,
      txProbes: rawProbes,
      summary: (json['summary'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'rules': rules.map((r) => r.toJson()).toList(),
        'txProbesHex': txProbes
            .map((p) => p.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' '))
            .toList(),
        'summary': summary,
      };
}

class WatchAiAutoConfigService {
  static String _storageKey(String watchName) =>
      'ai_watch_rule_${watchName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

  static Future<WatchAiConfig?> loadCachedConfig(String watchName) async {
    if (watchName.isEmpty) return null;
    final raw = await StorageService.getSetting<String>(_storageKey(watchName));
    if (raw == null || raw.isEmpty) return null;
    try {
      return WatchAiConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<WatchAiConfig?> analyzeAndSave({
    required String watchName,
    required String manufacturer,
    required String model,
    required List<String> logLines,
  }) async {
    final apiKey = await StorageService.getApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) return null;
    if (logLines.length < 3) return null;

    try {
      final res = await ApiService().post(ApiConstants.aiWatchAutoConfig, {
        'apiKey': apiKey.trim(),
        'model': model,
        'watchName': watchName,
        'manufacturer': manufacturer,
        'logs': logLines,
      });
      if (res['success'] == true && res['config'] is Map<String, dynamic>) {
        final cfg = WatchAiConfig.fromJson(res['config'] as Map<String, dynamic>);
        if (cfg.rules.isNotEmpty) {
          await StorageService.saveSetting(_storageKey(watchName), jsonEncode(cfg.toJson()));
          return cfg;
        }
      }
    } catch (_) {}
    return null;
  }
}

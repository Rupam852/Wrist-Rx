import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import 'watch_provider.dart';

enum WatchLogType { gatt, rx, tx, info, error }

class WatchLogEntry {
  final DateTime timestamp;
  final WatchLogType type;
  final String? uuid;
  final String? hexData;
  final String message;

  const WatchLogEntry({
    required this.timestamp,
    required this.type,
    this.uuid,
    this.hexData,
    required this.message,
  });

  String get tag {
    switch (type) {
      case WatchLogType.gatt:
        return 'GATT';
      case WatchLogType.rx:
        return 'RX';
      case WatchLogType.tx:
        return 'TX';
      case WatchLogType.info:
        return 'INFO';
      case WatchLogType.error:
        return 'ERR';
    }
  }

  String formatLine() {
    final ts = timestamp.toIso8601String().substring(11, 23);
    final uuidPart = (uuid != null && uuid!.isNotEmpty) ? ' [$uuid]' : '';
    final hexPart = (hexData != null && hexData!.isNotEmpty) ? ' HEX: $hexData' : '';
    return '[$ts] [$tag]$uuidPart $message$hexPart';
  }
}

final watchBleLogsProvider =
    StateNotifierProvider<WatchLogNotifier, List<WatchLogEntry>>((ref) {
  return WatchLogNotifier();
});

class WatchLogNotifier extends StateNotifier<List<WatchLogEntry>> {
  static const int _maxEntries = 500;

  WatchLogNotifier() : super(const []);

  void log({
    required WatchLogType type,
    required String message,
    String? uuid,
    List<int>? bytes,
  }) {
    final hex = (bytes != null && bytes.isNotEmpty)
        ? bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ')
        : null;

    final entry = WatchLogEntry(
      timestamp: DateTime.now(),
      type: type,
      uuid: uuid,
      hexData: hex,
      message: message,
    );

    final next = [...state, entry];
    state = next.length > _maxEntries ? next.sublist(next.length - _maxEntries) : next;
  }

  void clear() {
    state = const [];
  }

  String buildDeveloperReport({
    required WatchState watchState,
    required HealthReading health,
  }) {
    final buf = StringBuffer();
    buf.writeln('=== WRIST RX WATCH LOG REPORT ===');
    buf.writeln('Generated: ${DateTime.now().toIso8601String()}');
    buf.writeln('Watch Name: ${watchState.deviceName ?? "Not Connected"}');
    buf.writeln('Manufacturer: ${watchState.manufacturer ?? "Unknown"}');
    buf.writeln('Brand Profile: ${watchState.selectedBrandProfile?.brandName ?? "Auto"}');
    buf.writeln('Protocol: ${watchState.protocol.name}');
    buf.writeln('Status: ${watchState.status.name}');
    buf.writeln('Latest Decoded Vitals: HR=${health.heartRate.round()} BPM, '
        'BP=${health.systolic.round()}/${health.diastolic.round()} mmHg, '
        'SpO2=${health.spo2}%, Steps=${health.steps}');
    buf.writeln('Total Log Entries: ${state.length}');
    buf.writeln('--- RAW BLE & TELEMETRY LOGS ---');
    if (state.isEmpty) {
      buf.writeln('(No watch logs captured yet. Connect your smartwatch first.)');
    } else {
      for (final entry in state) {
        buf.writeln(entry.formatLine());
      }
    }
    return buf.toString();
  }
}

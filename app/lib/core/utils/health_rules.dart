import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Clinical status assessment for a health metric.
class MetricAssessment {
  final String label;
  final Color color;
  final bool isAbnormal;

  const MetricAssessment({
    required this.label,
    required this.color,
    this.isAbnormal = false,
  });
}

/// Real-life physiological bounds, clinical status classification, and safety rules.
class HealthRules {
  static const int dailyStepsGoal = 10000;

  // ── Sensor Noise / Physiological Sanity Bounds ───────────────────────────
  static bool isValidHeartRate(num? bpm) => bpm != null && bpm >= 25 && bpm <= 250;

  static bool isValidBloodPressure(num? sys, num? dia) =>
      sys != null &&
      dia != null &&
      sys >= 50 &&
      sys <= 260 &&
      dia >= 30 &&
      dia <= 160 &&
      sys > dia;

  static bool isValidSpo2(num? spo2) => spo2 != null && spo2 >= 50 && spo2 <= 100;

  static bool isValidSteps(num? steps) => steps != null && steps >= 0 && steps <= 250000;

  // ── Clinical Range Assessments ───────────────────────────────────────────
  static MetricAssessment heartRateStatus(double bpm) {
    if (bpm <= 0) {
      return const MetricAssessment(label: 'Waiting', color: AppColors.textMuted);
    }
    if (bpm < 60) {
      return const MetricAssessment(label: 'Low', color: AppColors.warning, isAbnormal: true);
    }
    if (bpm <= 100) {
      return const MetricAssessment(label: 'Normal', color: AppColors.success);
    }
    if (bpm <= 120) {
      return const MetricAssessment(label: 'Elevated', color: AppColors.warning, isAbnormal: true);
    }
    return const MetricAssessment(label: 'High', color: AppColors.error, isAbnormal: true);
  }

  static MetricAssessment bloodPressureStatus(double sys, double dia) {
    if (sys <= 0 || dia <= 0) {
      return const MetricAssessment(label: 'Waiting', color: AppColors.textMuted);
    }
    if (sys < 120 && dia < 80) {
      return const MetricAssessment(label: 'Optimal', color: AppColors.success);
    }
    if (sys < 130 && dia < 80) {
      return const MetricAssessment(label: 'Elevated', color: AppColors.warning);
    }
    if (sys < 140 && dia < 90) {
      return const MetricAssessment(label: 'Stage 1', color: AppColors.warning, isAbnormal: true);
    }
    return const MetricAssessment(label: 'High', color: AppColors.error, isAbnormal: true);
  }

  static MetricAssessment spo2Status(int spo2) {
    if (spo2 <= 0) {
      return const MetricAssessment(label: 'Waiting', color: AppColors.textMuted);
    }
    if (spo2 >= 95) {
      return const MetricAssessment(label: 'Normal', color: AppColors.success);
    }
    if (spo2 >= 90) {
      return const MetricAssessment(label: 'Monitor', color: AppColors.warning, isAbnormal: true);
    }
    return const MetricAssessment(label: 'Low', color: AppColors.error, isAbnormal: true);
  }

  static MetricAssessment stepsStatus(int steps) {
    final pct = ((steps / dailyStepsGoal) * 100).clamp(0, 999).round();
    if (steps == 0) {
      return const MetricAssessment(label: '0% goal', color: AppColors.textMuted);
    }
    if (steps >= dailyStepsGoal) {
      return const MetricAssessment(label: 'Goal Met', color: AppColors.success);
    }
    return MetricAssessment(label: '$pct% goal', color: AppColors.primary);
  }

  // ── Contact & Reminder Validation Rules ──────────────────────────────────
  static String normalizePhone(String input) =>
      input.replaceAll(RegExp(r'[^\d+]'), '');

  static bool isValidPhone(String input) {
    final digitsOnly = input.replaceAll(RegExp(r'\D'), '');
    return digitsOnly.length >= 10 && digitsOnly.length <= 15;
  }

  static String nextReminderCountdown(int hour, int minute, {DateTime? now}) {
    final current = now ?? DateTime.now();
    var target = DateTime(current.year, current.month, current.day, hour, minute);
    if (target.isBefore(current)) {
      target = target.add(const Duration(days: 1));
    }
    final diff = target.difference(current);
    if (diff.inMinutes <= 1) return 'Due now';
    if (diff.inHours == 0) return 'In ${diff.inMinutes}m';
    final remMins = diff.inMinutes % 60;
    return remMins == 0 ? 'In ${diff.inHours}h' : 'In ${diff.inHours}h ${remMins}m';
  }
}

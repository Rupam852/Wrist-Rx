import 'package:flutter_test/flutter_test.dart';
import 'package:wrist_rx/core/utils/health_rules.dart';

void main() {
  group('HealthRules physiological validation', () {
    test('rejects out-of-range heart rate and accepts normal range', () {
      expect(HealthRules.isValidHeartRate(10), isFalse);
      expect(HealthRules.isValidHeartRate(290), isFalse);
      expect(HealthRules.isValidHeartRate(72), isTrue);
    });

    test('validates blood pressure systolic > diastolic within bounds', () {
      expect(HealthRules.isValidBloodPressure(120, 80), isTrue);
      expect(HealthRules.isValidBloodPressure(80, 120), isFalse);
      expect(HealthRules.isValidBloodPressure(300, 80), isFalse);
    });

    test('validates SpO2 range 50..100', () {
      expect(HealthRules.isValidSpo2(98), isTrue);
      expect(HealthRules.isValidSpo2(105), isFalse);
      expect(HealthRules.isValidSpo2(20), isFalse);
    });
  });

  group('HealthRules clinical assessments', () {
    test('classifies heart rate zones accurately', () {
      expect(HealthRules.heartRateStatus(0).label, 'Waiting');
      expect(HealthRules.heartRateStatus(52).label, 'Low');
      expect(HealthRules.heartRateStatus(75).label, 'Normal');
      expect(HealthRules.heartRateStatus(110).label, 'Elevated');
      expect(HealthRules.heartRateStatus(135).label, 'High');
    });

    test('classifies blood pressure zones accurately', () {
      expect(HealthRules.bloodPressureStatus(115, 75).label, 'Optimal');
      expect(HealthRules.bloodPressureStatus(124, 78).label, 'Elevated');
      expect(HealthRules.bloodPressureStatus(135, 85).label, 'Stage 1');
      expect(HealthRules.bloodPressureStatus(150, 95).label, 'High');
    });

    test('classifies SpO2 zones accurately', () {
      expect(HealthRules.spo2Status(98).label, 'Normal');
      expect(HealthRules.spo2Status(92).label, 'Monitor');
      expect(HealthRules.spo2Status(85).label, 'Low');
    });
  });

  group('HealthRules contact & reminder helpers', () {
    test('validates 10-15 digit phone numbers', () {
      expect(HealthRules.isValidPhone('+91 98765 43210'), isTrue);
      expect(HealthRules.isValidPhone('12345'), isFalse);
    });

    test('computes next reminder countdown', () {
      final now = DateTime(2026, 12, 27, 10, 0);
      expect(HealthRules.nextReminderCountdown(11, 20, now: now), 'In 1h 20m');
      expect(HealthRules.nextReminderCountdown(10, 0, now: now), 'Due now');
    });
  });
}

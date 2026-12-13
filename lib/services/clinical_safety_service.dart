import '../models/order_set_model.dart';

class SafetyAlert {
  final bool isEmergencyCritical;
  final String title;
  final String detail;
  final String suggestedAdjustment;

  SafetyAlert({
    required this.isEmergencyCritical,
    required this.title,
    required this.detail,
    this.suggestedAdjustment = '',
  });
}

class ClinicalSafetyService {
  static List<SafetyAlert> auditOrderBeforePrint({
    required DoctorOrderSet orderSet,
    required double? weightKg,
  }) {
    final alerts = <SafetyAlert>[];
    final medLines = [
      ...orderSet.statMedications,
      ...orderSet.maintenanceMedications,
    ];
    final allOrdersText = [...medLines, ...orderSet.ivFluids].join(' \n ');
    final allLower = allOrdersText.toLowerCase();

    final historyAndImpression = [
      orderSet.workingImpression,
      orderSet.secondarySurvey['symptoms'] ?? '',
      orderSet.secondarySurvey['past_history'] ?? '',
      orderSet.secondarySurvey['medications'] ?? '',
    ].join(' ').toLowerCase();

    final allergiesLower =
        (orderSet.secondarySurvey['allergies'] ?? '').toLowerCase();
    final circLower =
        (orderSet.primarySurvey['circulation'] ?? '').toLowerCase();

    final hasWeightFormula = allLower.contains('{weight*') ||
        allLower.contains('mg/kg') ||
        allLower.contains('mcg/kg');

    if (hasWeightFormula && (weightKg == null || weightKg <= 0)) {
      alerts.add(SafetyAlert(
        isEmergencyCritical: true,
        title: 'Weight Missing for Weight-Based Orders',
        detail:
            'Weight-based orders are present but patient weight (kg) is not entered.',
        suggestedAdjustment:
            'Enter patient weight in kg first to verify weight-based doses and fluids.',
      ));
    }

    if (allergiesLower.isNotEmpty &&
        !allergiesLower.contains('nkda') &&
        !allergiesLower.contains('no known')) {
      if ((allergiesLower.contains('penicillin') ||
              allergiesLower.contains('ampicillin')) &&
          (allLower.contains('ampicillin') ||
              allLower.contains('amoxicillin'))) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Penicillin Allergy Conflict',
          detail:
              'Allergy history notes "$allergiesLower" while a penicillin drug is ordered.',
          suggestedAdjustment:
              'Verify allergy severity and select an alternative agent.',
        ));
      }
    }

    if (allLower.contains('isdn') || allLower.contains('nitroglycerin')) {
      if (circLower.contains('hypotens') ||
          historyAndImpression.contains('rv') ||
          historyAndImpression.contains('inferior')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Nitrate / ISDN Preload Warning',
          detail:
              'ISDN / Nitroglycerin ordered with hypotension or inferior/RV risk.',
          suggestedAdjustment:
              'Confirm blood pressure and volume status before nitrate use.',
        ));
      }
    }

    return alerts;
  }
}

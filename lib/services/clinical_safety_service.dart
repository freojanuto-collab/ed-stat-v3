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

    // 1. Check if weight is missing when weight-based orders exist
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
            'Enter patient weight in kg first, then recompute mg/kg, mcg/kg, and fluid bolus/maintenance orders.',
      ));
    } else if (weightKg != null && (weightKg < 1.5 || weightKg > 250)) {
      alerts.add(SafetyAlert(
        isEmergencyCritical: true,
        title: 'Unusual Patient Weight Entered (${weightKg} kg)',
        detail:
            'Entered weight (${weightKg} kg) is outside standard clinical bounds.',
        suggestedAdjustment:
            'Verify actual patient weight in kg and re-check all weight-scaled medications and IV fluid volumes.',
      ));
    }

    // 2. Audit inputted mg or g doses against entered weight (kg) and suggest adjusted doses
    if (weightKg != null && weightKg > 0) {
      for (final line in medLines) {
        final resolved = DoctorOrderSet.resolveWeightTokens(line, weightKg);
        final mgMatch = RegExp(
                r'\b(\d+(?:\.\d+)?)\s*(mg|g)\b',
                caseSensitive: false)
            .firstMatch(resolved);
        if (mgMatch != null) {
          final rawNum = double.tryParse(mgMatch.group(1) ?? '');
          final unit = (mgMatch.group(2) ?? 'mg').toLowerCase();
          if (rawNum != null) {
            final doseMg = unit == 'g' ? rawNum * 1000.0 : rawNum;
            final mgPerKg = doseMg / weightKg;

            // Flag extreme per-kg single dose (> 100 mg/kg single dose or < 0.01 mg/kg unless micro-dose)
            if (mgPerKg > 100.0 && !resolved.toLowerCase().contains('max')) {
              final suggested10 = (weightKg * 10.0).toStringAsFixed(1);
              final suggested15 = (weightKg * 15.0).toStringAsFixed(1);
              alerts.add(SafetyAlert(
                isEmergencyCritical: true,
                title: 'High Dose for ${weightKg} kg (${mgPerKg.toStringAsFixed(1)} mg/kg)',
                detail:
                    'Order "$resolved" equals ${mgPerKg.toStringAsFixed(1)} mg/kg for a ${weightKg} kg patient.',
                suggestedAdjustment:
                    'Recheck dose for ${weightKg} kg (e.g., 10 mg/kg = ${suggested10} mg or 15 mg/kg = ${suggested15} mg, capped at reference max daily dose).',
              ));
            }

            // Flag adult large doses (e.g., >= 1000 mg) when weight is low (< 25 kg)
            if (weightKg < 25.0 && doseMg >= 1000.0) {
              final suggested15 = (weightKg * 15.0).toStringAsFixed(1);
              alerts.add(SafetyAlert(
                isEmergencyCritical: true,
                title: 'Large Dose (${doseMg.toInt()} mg) in ${weightKg} kg Patient',
                detail:
                    'Order "$resolved" has a high total mg dose for a ${weightKg} kg patient.',
                suggestedAdjustment:
                    'Adjust to weight-based dosing for ${weightKg} kg (example: at 15 mg/kg/dose -> ${suggested15} mg; verify against reference protocol).',
              ));
            }
          }
        }
      }
    }

    // 3. Suggest eGFR / CKD / AKI adjustments when renal history is noted
    if (historyAndImpression.contains('ckd') ||
        historyAndImpression.contains('aki') ||
        historyAndImpression.contains('renal') ||
        historyAndImpression.contains('kidney')) {
      alerts.add(SafetyAlert(
        isEmergencyCritical: false,
        title: 'CKD / AKI / Renal History — Adjust by eGFR & Weight',
        detail:
            'Renal impairment/CKD/AKI noted in history or impression.',
        suggestedAdjustment:
            'Check latest eGFR / CrCl and actual/adjusted body weight; reduce or extend intervals for renally cleared drugs and avoid nephrotoxins/NSAIDs unless cleared.',
      ));
    }

    if (allLower.contains('isdn') || allLower.contains('nitroglycerin')) {
      if (circLower.contains('hypotens') ||
          historyAndImpression.contains('rv') ||
          historyAndImpression.contains('right ventricular') ||
          historyAndImpression.contains('inferior')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Nitrate / ISDN Preload Warning',
          detail:
              'ISDN / Nitroglycerin ordered with hypotension or Inferior/RV MI risk.',
          suggestedAdjustment:
              'Hold nitrates if SBP < 90–100 mmHg or RV infarct suspected; confirm hemodynamic stability and volume status.',
        ));
      }
    }

    if (historyAndImpression.contains('bleed') ||
        historyAndImpression.contains('ugib') ||
        historyAndImpression.contains('melena')) {
      if (allLower.contains('aspirin') ||
          allLower.contains('ketorolac') ||
          allLower.contains('enoxaparin') ||
          allLower.contains('heparin')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Active Bleeding Contraindication',
          detail:
              'Antiplatelet, NSAID, or Anticoagulant present in suspected GI bleeding.',
          suggestedAdjustment:
              'Hold aspirin, NSAIDs, or anticoagulants unless explicitly cleared after bleeding control/assessment.',
        ));
      }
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
              'Switch to a non-cross-reactive alternative per allergy severity and your uploaded references.',
        ));
      }
      if (allergiesLower.contains('nsaid') &&
          (allLower.contains('aspirin') || allLower.contains('ketorolac'))) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'NSAID / Aspirin Allergy Conflict',
          detail:
              'Allergy history notes "$allergiesLower" while Aspirin or Ketorolac is ordered.',
          suggestedAdjustment:
              'Avoid NSAIDs/Aspirin and use an alternative analgesic/antiplatelet per clinical indication.',
        ));
      }
    }

    if (allLower.contains('norepinephrine')) {
      alerts.add(SafetyAlert(
        isEmergencyCritical: true,
        title: 'High-Alert Vasopressor (Norepinephrine)',
        detail:
            'Norepinephrine infusion ordered.',
        suggestedAdjustment:
            'Confirm fluid resuscitation first, verify dilution (mcg/mL), and titrate to target MAP/BP.',
      ));
    }

    return alerts;
  }
}

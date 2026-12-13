import '../models/order_set_model.dart';

class SafetyAlert {
  final bool isEmergencyCritical;
  final String category; // 'Dose & Route', 'Weight Cross-Check', 'AKI / CKD & eGFR'
  final String title;
  final String detail;
  final String suggestedAdjustment;

  SafetyAlert({
    required this.isEmergencyCritical,
    required this.category,
    required this.title,
    required this.detail,
    this.suggestedAdjustment = '',
  });
}

class ClinicalSafetyService {
  static List<SafetyAlert> auditOrderBeforePrint({
    required DoctorOrderSet orderSet,
    required double? weightKg,
    double? egfrMlMin,
  }) {
    final alerts = <SafetyAlert>[];
    final statLines = orderSet.statMedications;
    final maintLines = orderSet.maintenanceMedications;
    final medLines = [...statLines, ...maintLines];
    final allOrdersText = [...medLines, ...orderSet.ivFluids].join(' \n ');
    final allLower = allOrdersText.toLowerCase();

    final historyAndImpression = [
      orderSet.workingImpression,
      orderSet.secondarySurvey['symptoms'] ?? '',
      orderSet.secondarySurvey['past_history'] ?? '',
      orderSet.secondarySurvey['medications'] ?? '',
      orderSet.secondarySurvey['events'] ?? '',
    ].join(' ').toLowerCase();

    final allergiesLower =
        (orderSet.secondarySurvey['allergies'] ?? '').toLowerCase();
    final circLower =
        (orderSet.primarySurvey['circulation'] ?? '').toLowerCase();

    final hasRenalCondition = historyAndImpression.contains('ckd') ||
        historyAndImpression.contains('aki') ||
        historyAndImpression.contains('renal') ||
        historyAndImpression.contains('kidney') ||
        historyAndImpression.contains('hemodialysis') ||
        historyAndImpression.contains('dialysis') ||
        (egfrMlMin != null && egfrMlMin < 60);

    // 1. WEIGHT CROSS-REFERENCE WITH COMPUTATION & DOCTOR'S ORDER
    final hasWeightFormula = allLower.contains('{weight*') ||
        allLower.contains('mg/kg') ||
        allLower.contains('mcg/kg') ||
        allLower.contains('u/kg');

    if (weightKg == null || weightKg <= 0) {
      if (hasWeightFormula || medLines.isNotEmpty) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: hasWeightFormula,
          category: 'Weight Cross-Check',
          title: hasWeightFormula
              ? 'Missing Weight for Weight-Based Orders'
              : 'Patient Weight (kg) Not Recorded',
          detail: hasWeightFormula
              ? "Doctor's Order contains weight-scaled/per-kg dosing ({WEIGHT*...}, mg/kg, or mcg/kg) without a patient weight (kg)."
              : "Cross-check medication doses against patient weight (kg) before finalizing Doctor's Order.",
          suggestedAdjustment:
              'Enter patient weight in kg to verify per-kg calculations and order lines.',
        ));
      }
    } else {
      if (weightKg < 1.5 || weightKg > 250) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          category: 'Weight Cross-Check',
          title: 'Out-of-Range Patient Weight (${weightKg} kg)',
          detail:
              'Entered weight (${weightKg} kg) is outside typical clinical range; all weight-based computations depend on this value.',
          suggestedAdjustment:
              'Re-verify actual patient weight (kg) and re-check all calculated doses and fluid volumes.',
        ));
      }

      // Cross-check numeric mg/g doses against weight (kg)
      for (final line in medLines) {
        final resolved = DoctorOrderSet.resolveWeightTokens(line, weightKg);
        final mgMatch = RegExp(r'\b(\d+(?:\.\d+)?)\s*(mg|g)\b',
                caseSensitive: false)
            .firstMatch(resolved);
        if (mgMatch != null) {
          final rawNum = double.tryParse(mgMatch.group(1) ?? '');
          final unit = (mgMatch.group(2) ?? 'mg').toLowerCase();
          if (rawNum != null) {
            final doseMg = unit == 'g' ? rawNum * 1000.0 : rawNum;
            final mgPerKg = doseMg / weightKg;

            if (mgPerKg > 100.0 && !resolved.toLowerCase().contains('max')) {
              final ref10 = (weightKg * 10.0).toStringAsFixed(1);
              final ref15 = (weightKg * 15.0).toStringAsFixed(1);
              alerts.add(SafetyAlert(
                isEmergencyCritical: true,
                category: 'Weight Cross-Check',
                title:
                    'High Dose vs Weight (${mgPerKg.toStringAsFixed(1)} mg/kg at ${weightKg} kg)',
                detail:
                    'Line "$resolved" equals ${mgPerKg.toStringAsFixed(1)} mg/kg for ${weightKg} kg.',
                suggestedAdjustment:
                    'Verify calculation for ${weightKg} kg (e.g., 10 mg/kg = ${ref10} mg; 15 mg/kg = ${ref15} mg; check max daily cap).',
              ));
            }
          }
        }
      }
    }

    // 2. DOSE & ROUTE CHECK ON DOCTOR'S ORDER MEDICATIONS
    final routeRegex = RegExp(
      r'\b(po|iv|im|sc|sq|sl|pr|nebuliz\w*|tab\w*|cap\w*|syrup|suspension|vial|drip|infusion|bolus)\b',
      caseSensitive: false,
    );
    final doseRegex = RegExp(
      r'(\d+(?:\.\d+)?\s*(mg|mcg|g|iu|units|mEq|mmol|mL|cc))',
      caseSensitive: false,
    );

    for (final line in medLines) {
      final resolved = DoctorOrderSet.resolveWeightTokens(line, weightKg);
      final hasDose = doseRegex.hasMatch(resolved);
      final hasRoute = routeRegex.hasMatch(resolved);

      if (!hasDose || !hasRoute) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          category: 'Dose & Route',
          title: !hasDose && !hasRoute
              ? 'Missing Dose & Route in Order'
              : (!hasDose ? 'Missing Dose in Order' : 'Missing Route in Order'),
          detail: 'Medication line "$resolved" is missing ${!hasDose && !hasRoute ? "a dose and route" : (!hasDose ? "a dose" : "a route (e.g., PO, IV, IM, SC, SL)")}.',
          suggestedAdjustment:
              'Specify explicit dose and route (e.g., PO, IV, IM, SC, SL) before signing.',
        ));
      }

      final rLower = resolved.toLowerCase();
      if ((rLower.contains('isdn') || rLower.contains('nitroglycerin')) &&
          rLower.contains('iv') &&
          !rLower.contains('drip') &&
          !rLower.contains('infusion')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          category: 'Dose & Route',
          title: 'Verify Route for Nitrate / Nitroglycerin',
          detail: 'Line "$resolved" mentions IV without explicit infusion/drip rate.',
          suggestedAdjustment:
              'Confirm route (SL tab vs controlled IV infusion/drip) and hemodynamic status.',
        ));
      }
    }

    // 3. AKI / CKD & eGFR DOSE ADJUSTMENT GUARDRAIL
    if (hasRenalCondition) {
      final egfrLabel =
          egfrMlMin != null ? 'eGFR ${egfrMlMin.toStringAsFixed(0)} mL/min' : 'eGFR not entered';
      alerts.add(SafetyAlert(
        isEmergencyCritical: true,
        category: 'AKI / CKD & eGFR',
        title: 'AKI / CKD Renal Guardrail ($egfrLabel)',
        detail:
            'Patient history/impression indicates AKI, CKD, or renal impairment ($egfrLabel).',
        suggestedAdjustment: egfrMlMin != null
            ? 'Adjust renally cleared doses/intervals for eGFR ${egfrMlMin.toStringAsFixed(0)} mL/min and avoid nephrotoxins (NSAIDs, aminoglycosides, contrast if unadjusted).'
            : 'Enter current eGFR (mL/min/1.73m²) and adjust renally cleared drug doses/intervals; avoid nephrotoxins unless clinically cleared.',
      ));
    }

    // Allergy & Preload guardrails
    if (allergiesLower.isNotEmpty &&
        !allergiesLower.contains('nkda') &&
        !allergiesLower.contains('no known')) {
      if ((allergiesLower.contains('penicillin') ||
              allergiesLower.contains('ampicillin')) &&
          (allLower.contains('ampicillin') ||
              allLower.contains('amoxicillin'))) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          category: 'Dose & Route',
          title: 'Penicillin Allergy Conflict',
          detail:
              'Allergy history notes "$allergiesLower" while a penicillin medication is ordered.',
          suggestedAdjustment:
              'Avoid penicillin agents and verify safe alternative.',
        ));
      }
    }

    if (allLower.contains('isdn') || allLower.contains('nitroglycerin')) {
      if (circLower.contains('hypotens') ||
          historyAndImpression.contains('rv') ||
          historyAndImpression.contains('inferior')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          category: 'Dose & Route',
          title: 'Nitrate / ISDN Preload Warning',
          detail:
              'ISDN / Nitroglycerin ordered with hypotension or RV/inferior risk.',
          suggestedAdjustment:
              'Verify BP and preload status before administering nitrates.',
        ));
      }
    }

    return alerts;
  }
}

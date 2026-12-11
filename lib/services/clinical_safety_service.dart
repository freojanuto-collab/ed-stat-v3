import '../models/order_set_model.dart';

class SafetyAlert {
  final bool isEmergencyCritical;
  final String title;
  final String detail;

  SafetyAlert({
    required this.isEmergencyCritical,
    required this.title,
    required this.detail,
  });
}

class ClinicalSafetyService {
  static List<SafetyAlert> auditOrderBeforePrint({
    required DoctorOrderSet orderSet,
    required double? weightKg,
  }) {
    final alerts = <SafetyAlert>[];
    final allOrdersText = [
      ...orderSet.statMedications,
      ...orderSet.maintenanceMedications,
      ...orderSet.ivFluids,
    ].join(' \n ').toLowerCase();

    final impressionLower = orderSet.workingImpression.toLowerCase();
    final allergiesLower = (orderSet.secondarySurvey['allergies'] ?? '').toLowerCase();
    final circLower = (orderSet.primarySurvey['circulation'] ?? '').toLowerCase();

    if (allOrdersText.contains('{weight*') && (weightKg == null || weightKg <= 0)) {
      alerts.add(SafetyAlert(
        isEmergencyCritical: true,
        title: 'Patient Weight (kg) Missing',
        detail:
            'Weight-based medications/fluids are present ({WEIGHT}). Enter patient weight in kg to compute exact doses.',
      ));
    }

    if (weightKg != null && weightKg > 0 && weightKg < 35) {
      if (allOrdersText.contains('2 g') || allOrdersText.contains('320 mg') || allOrdersText.contains('40 mg iv')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Adult Fixed Dose in Pediatric/Low-Weight Patient (${weightKg} kg)',
          detail:
              'Verify fixed adult doses (Ceftriaxone 2g, Furosemide 40mg, Aspirin 320mg) against pediatric mg/kg limits.',
        ));
      }
    }

    if (allOrdersText.contains('isdn') || allOrdersText.contains('nitroglycerin')) {
      if (circLower.contains('hypotens') ||
          impressionLower.contains('rv') ||
          impressionLower.contains('right ventricular') ||
          impressionLower.contains('inferior')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Nitrate / ISDN Preload Warning',
          detail:
              'ISDN / Nitroglycerin ordered with Inferior/RV MI or hypotension risk. Verify SBP >= 100 mmHg and rule out V4R elevation or PDE-5 inhibitor use.',
        ));
      }
    }

    if (impressionLower.contains('bleed') || impressionLower.contains('ugib') || impressionLower.contains('melena')) {
      if (allOrdersText.contains('aspirin') ||
          allOrdersText.contains('ketorolac') ||
          allOrdersText.contains('enoxaparin') ||
          allOrdersText.contains('heparin')) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Active Bleeding Contraindication',
          detail:
              'Antiplatelet, NSAID, or Anticoagulant detected in suspected GI Bleeding. Hold unless explicitly cleared.',
        ));
      }
    }

    if (allergiesLower.isNotEmpty &&
        !allergiesLower.contains('nkda') &&
        !allergiesLower.contains('no known')) {
      if ((allergiesLower.contains('penicillin') || allergiesLower.contains('ampicillin')) &&
          (allOrdersText.contains('ampicillin') || allOrdersText.contains('amoxicillin'))) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'Penicillin Allergy Conflict',
          detail: 'Allergy history notes "$allergiesLower" while a penicillin antibiotic is ordered.',
        ));
      }
      if (allergiesLower.contains('nsaid') &&
          (allOrdersText.contains('aspirin') || allOrdersText.contains('ketorolac'))) {
        alerts.add(SafetyAlert(
          isEmergencyCritical: true,
          title: 'NSAID / Aspirin Allergy Conflict',
          detail: 'Allergy history notes "$allergiesLower" while Aspirin or Ketorolac is ordered.',
        ));
      }
    }

    if (allOrdersText.contains('norepinephrine')) {
      alerts.add(SafetyAlert(
        isEmergencyCritical: true,
        title: 'High-Alert Vasopressor (Norepinephrine)',
        detail:
            'Ensure intravascular volume resuscitation prior to/during infusion, verify 80 mcg/mL dilution, and use secure proximal large-bore IV or central line.',
      ));
    }

    return alerts;
  }
}

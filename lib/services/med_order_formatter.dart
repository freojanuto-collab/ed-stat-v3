import '../models/medication_model.dart';

class MedOrderFormatter {
  static String cleanNumber(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toString();

  static String getTag(String rawNotes, String prefix) {
    final target = '${prefix.toLowerCase()}:';
    for (final seg in rawNotes.split('|')) {
      final s = seg.trim();
      if (s.toLowerCase().startsWith(target)) {
        return s.substring(target.length).trim();
      }
    }
    return '';
  }

  static String baseMassUnit(String unit) {
    final l = unit.trim().toLowerCase();
    if (l.startsWith('units')) return 'units';
    if (l.startsWith('mcg')) return 'mcg';
    if (l.startsWith('meq')) return 'mEq';
    if (l.startsWith('g/') || l == 'g') return 'g';
    return 'mg';
  }

  static String normalizeRoute(String rawRoute) {
    switch (rawRoute.trim().toLowerCase()) {
      case 'tablet/capsule':
      case 'tablet':
      case 'capsule':
      case 'syrup/suspension':
      case 'oral':
        return 'PO';
      case 'iv push':
      case 'vial':
        return 'IV';
      case 'iv infusion':
        return 'IV infusion';
      case 'iv bolus + infusion':
        return 'IV bolus + infusion';
      case 'nebulization':
        return 'via nebulization';
      default:
        return rawRoute.trim();
    }
  }

  static String extractSafeChartNote(String rawNotes) {
    final kept = <String>[];
    for (final seg in rawNotes.split('|')) {
      final s = seg.trim();
      if (s.isEmpty) continue;
      final lower = s.toLowerCase();
      if (lower.startsWith('strength:') ||
          lower.startsWith('route_detail:') ||
          lower.startsWith('duration:') ||
          lower.startsWith('course:') ||
          lower.startsWith('prn_reason:') ||
          lower.startsWith('pdf_override:') ||
          lower.startsWith('hold:') ||
          lower.startsWith('bag_') ||
          lower.startsWith('diluent:') ||
          lower.startsWith('inf_') ||
          lower.startsWith('maxunit:') ||
          lower.startsWith('reference:')) {
        continue;
      }
      final cleaned = s
          .replaceAll(
            RegExp(r'\(?reference:[^)]*\)?', caseSensitive: false),
            '',
          )
          .replaceAll(
            RegExp(r'\b(jauod|polbos|anst)\b', caseSensitive: false),
            '',
          )
          .trim();
      if (cleaned.isNotEmpty) kept.add(cleaned);
    }
    return kept.join('; ');
  }

  static String formatSig(
    CustomMedication med, {
    double? weightKg,
    bool forceStat = false,
  }) {
    final override = getTag(med.notes, 'pdf_override');
    if (override.isNotEmpty) return override;

    final g = med.genericName.trim();
    final b = med.brandName.trim();
    final name = b.isEmpty ? (g.isEmpty ? 'Medication' : g) : '$g ($b)';

    final unitTrim = med.doseUnit.trim();
    final unitLower = unitTrim.toLowerCase();
    final baseUnit = baseMassUnit(unitTrim);
    final routeDetail = getTag(med.notes, 'route_detail');
    final route = routeDetail.isNotEmpty ? routeDetail : normalizeRoute(med.route);

    double resolvedDose = med.doseValue;
    String doseSegment;
    if (unitLower.endsWith('/dose')) {
      doseSegment = '${cleanNumber(resolvedDose)} ${unitLower == 'g/dose' ? 'g' : baseUnit}';
    } else if (unitLower == 'mg/kg/dose' || unitLower == 'mcg/kg' || unitLower == 'units/kg') {
      if (weightKg != null && weightKg > 0) {
        resolvedDose = med.doseValue * weightKg;
        if (med.maxDailyMg > 0 && resolvedDose > med.maxDailyMg) {
          resolvedDose = med.maxDailyMg;
        }
        doseSegment = '${cleanNumber(double.parse(resolvedDose.toStringAsFixed(1)))} $baseUnit';
      } else {
        doseSegment = '${cleanNumber(med.doseValue)} $unitTrim';
      }
    } else if (unitLower == 'mg/kg/day') {
      final div = med.dividesPerDay > 0 ? med.dividesPerDay : 1;
      if (weightKg != null && weightKg > 0) {
        resolvedDose = (med.doseValue * weightKg) / div;
        doseSegment = '${cleanNumber(double.parse(resolvedDose.toStringAsFixed(1)))} mg';
      } else {
        doseSegment = '${cleanNumber(med.doseValue)} mg/kg/day';
      }
    } else {
      doseSegment = '${cleanNumber(med.doseValue)} $unitTrim';
    }

    final strengthTag = getTag(med.notes, 'strength');
    final unitStrength = double.tryParse(
          RegExp(r'(\d+(?:\.\d+)?)').firstMatch(strengthTag)?.group(1) ?? '',
        ) ??
        (med.stockMg > 0 ? med.stockMg : null);
    final isTab = med.route.toLowerCase().contains('tablet') ||
        strengthTag.toLowerCase().contains('tab');
    String countPart = '';
    if (isTab &&
        unitStrength != null &&
        unitStrength > 0 &&
        !unitLower.contains('/kg/day') &&
        (baseUnit == 'mg' || baseUnit == 'mcg' || baseUnit == 'g')) {
      final count = resolvedDose / unitStrength;
      if (count > 0 && (count - count.round()).abs() < 0.05) {
        final n = count.round();
        final label = strengthTag.isNotEmpty
            ? strengthTag
            : '${cleanNumber(unitStrength)} $baseUnit/tab';
        countPart = ', $n ${n == 1 ? 'tablet' : 'tablets'} ($label)';
      }
    }

    final freq = med.frequency.trim();
    final prnReason = getTag(med.notes, 'prn_reason');
    final isStat = forceStat ||
        med.isEmergency ||
        med.route.toLowerCase().contains('bolus');
    String schedule = freq;
    if (prnReason.isNotEmpty && !schedule.toUpperCase().contains('PRN')) {
      schedule = schedule.isEmpty ? 'PRN $prnReason' : '$schedule PRN $prnReason';
    }
    if (isStat && !schedule.toUpperCase().contains('STAT')) {
      schedule = schedule.isEmpty ? 'STAT' : '$schedule STAT';
    }

    final dur = getTag(med.notes, 'duration');
    final durPart =
        (dur.isNotEmpty && dur.toLowerCase() != 'continuous') ? ', $dur' : '';

    final hold = getTag(med.notes, 'hold');
    final safeNote = extractSafeChartNote(med.notes);
    final noteParts = <String>[
      if (safeNote.isNotEmpty) safeNote,
      if (hold.isNotEmpty) 'hold $hold',
    ];
    final notePart = noteParts.isEmpty ? '' : ' (${noteParts.join('; ')})';

    return '$name: $doseSegment$countPart $route${schedule.isEmpty ? '' : ' $schedule'}$durPart$notePart'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

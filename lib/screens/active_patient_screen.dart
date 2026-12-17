String _getMedMetaTag(CustomMedication med, String prefix) {
    for (final segment in med.notes.split('|')) {
      final s = segment.trim();
      if (s.toLowerCase().startsWith(prefix.toLowerCase())) {
        return s.substring(prefix.length).trim();
      }
    }
    return '';
  }

  String _extractInfusionDuration(CustomMedication med) {
    final val = _getMedMetaTag(med, 'duration:');
    return val.isNotEmpty ? val : 'Continuous';
  }

  String _baseMassUnit(String unitStr) {
    final lower = unitStr.toLowerCase();
    if (lower.startsWith('units')) return 'units';
    if (lower.startsWith('mcg')) return 'mcg';
    if (lower.startsWith('g/')) return 'g';
    return 'mg';
  }

  List<String> _buildFormattedMedOrderLines(CustomMedication med,
      {double? overrideWeight}) {
    final name = _formatMedDisplayTitle(med);
    final cleanVal = _cleanNumber(med.doseValue);
    final unitLower = med.doseUnit.trim().toLowerCase();
    final routeLower = med.route.trim().toLowerCase();
    final isBolusInfusion =
        routeLower.contains('bolus') && routeLower.contains('infusion');
    final isInfusion = routeLower.contains('infusion');
    final massUnit = _baseMassUnit(med.doseUnit);
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';
    final wt = overrideWeight ?? _weightKg;

    if (isBolusInfusion) {
      final isBolusPerKg = unitLower.contains('/kg');
      final rawBolus = isBolusPerKg
          ? ((wt != null && wt > 0) ? med.doseValue * wt : 0.0)
          : med.doseValue;
      final bolusCap = med.maxDailyMg;
      final bolusExceeded = bolusCap > 0 && rawBolus > bolusCap;
      final finalBolus = bolusExceeded ? bolusCap : rawBolus;
      final bolusStr =
          _cleanNumber(double.parse(finalBolus.toStringAsFixed(1)));
      final capNote = bolusExceeded
          ? ' [capped at Max ${_cleanNumber(bolusCap)} $massUnit]'
          : '';
      final bolusLine =
          '$name: $bolusStr $massUnit IV Push bolus$capNote';

      final infRate =
          double.tryParse(_getMedMetaTag(med, 'inf_rate:')) ?? 0.0;
      final infUnit = _getMedMetaTag(med, 'inf_unit:');
      final infMax = double.tryParse(_getMedMetaTag(med, 'inf_max:')) ?? 0.0;
      final infMaxUnit = _getMedMetaTag(med, 'inf_max_unit:');
      final infMassUnit = _baseMassUnit(infUnit);
      final isInfPerKg = infUnit.toLowerCase().contains('/kg');
      final isInfPerMin = infUnit.toLowerCase().endsWith('/min');

      if (infRate <= 0) return [bolusLine];

      double rawInfPerHr = isInfPerKg
          ? ((wt != null && wt > 0) ? infRate * wt : 0.0)
          : infRate;
      if (isInfPerMin) rawInfPerHr *= 60.0;
      final infExceeded = infMax > 0 && rawInfPerHr > infMax;
      final finalInfPerHr = infExceeded ? infMax : rawInfPerHr;

      final bagAmt = double.tryParse(_getMedMetaTag(med, 'bag_amt:')) ?? 0.0;
      final bagMl = double.tryParse(_getMedMetaTag(med, 'bag_ml:')) ?? 0.0;
      final bagDil = _getMedMetaTag(med, 'bag_diluent:');
      final double ccPerHr =
          (bagAmt > 0 && bagMl > 0) ? (finalInfPerHr / bagAmt) * bagMl : 0.0;

      final infValStr =
          _cleanNumber(double.parse(finalInfPerHr.toStringAsFixed(1)));
      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${_cleanNumber(bagAmt)} $infMassUnit + ${_cleanNumber(bagMl)}cc ${bagDil.isEmpty ? "D5W" : bagDil})'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final maxLabel = infMax > 0
          ? ' [Max ${_cleanNumber(infMax)} ${infMaxUnit.isEmpty ? "$infMassUnit/hr" : infMaxUnit}]'
          : '';
      final duration = _extractInfusionDuration(med);

      final infLine =
          '$name Drip$bagLabel: Start at $infValStr $infMassUnit/hr$ccLabel continuous IV infusion$maxLabel for $duration';
      return [bolusLine, infLine];
    }

    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'units/dose';
    String doseSegment;
    if (isFlat) {
      final unitShort = unitLower == 'g/dose' ? 'g' : massUnit;
      doseSegment = '$cleanVal $unitShort';
    } else if (wt != null &&
        wt > 0 &&
        (unitLower == 'mg/kg/dose' ||
            unitLower == 'units/kg' ||
            unitLower == 'mcg/kg')) {
      double totalVal = med.doseValue * wt;
      if (med.maxDailyMg > 0 && totalVal > med.maxDailyMg) {
        totalVal = med.maxDailyMg;
      }
      final volStr = med.stockMg > 0
          ? ' (${((totalVal / med.stockMg) * med.stockMl).toStringAsFixed(1)} mL)'
          : '';
      doseSegment =
          '${_cleanNumber(double.parse(totalVal.toStringAsFixed(1)))} $massUnit$volStr ($cleanVal ${med.doseUnit})';
    } else if (wt != null && wt > 0 && unitLower == 'mg/kg/day') {
      final div = med.dividesPerDay > 0 ? med.dividesPerDay : 1;
      final perDoseMg = (med.doseValue * wt) / div;
      final volStr = med.stockMg > 0
          ? ' (${((perDoseMg / med.stockMg) * med.stockMl).toStringAsFixed(1)} mL)'
          : '';
      doseSegment =
          '${_cleanNumber(double.parse(perDoseMg.toStringAsFixed(1)))} mg$volStr ($cleanVal mg/kg/day)';
    } else {
      doseSegment = '$cleanVal ${med.doseUnit}';
    }

    if (isInfusion) {
      final duration = _extractInfusionDuration(med);
      return [
        '$name: $doseSegment IV as an infusion to run for $duration$freqPart'
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim()
      ];
    }

    return [
      '$name: $doseSegment ${med.route.trim()}$freqPart'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim()
    ];
  }

  String _buildFormattedMedOrderLine(CustomMedication med,
      {double? overrideWeight}) {
    return _buildFormattedMedOrderLines(med, overrideWeight: overrideWeight)
        .join(' | ');
  }

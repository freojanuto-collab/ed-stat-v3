import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../services/dose_calculator_service.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';

class DoseCalculatorScreen extends StatefulWidget {
  final Function(String line, {required bool isEmergency}) onInsertOrderLine;

  const DoseCalculatorScreen({
    super.key,
    required this.onInsertOrderLine,
  });

  @override
  State<DoseCalculatorScreen> createState() => _DoseCalculatorScreenState();
}

class _DripPreset {
  final String id, label, mixName, unit, diluent;
  final double drugAmt, volMl, defaultDose;

  const _DripPreset({
    required this.id,
    required this.label,
    required this.mixName,
    required this.drugAmt,
    required this.volMl,
    required this.defaultDose,
    required this.unit,
    required this.diluent,
  });
}

class _DoseCalculatorScreenState extends State<DoseCalculatorScreen> {
  static const String _usagePrefsKey = 'ed_stat_drip_usage_counts_v1';

  final _weightCtrl = TextEditingController(text: '70');
  String _ageFilter = 'All';
  List<CustomMedication> _meds = [];
  Map<String, int> _dripUsageCounts = {};

  String? _selectedPresetId;
  final _dripDrugCtrl = TextEditingController();
  final _dripDoseCtrl = TextEditingController(text: '0.1');
  final _dripBagMgCtrl = TextEditingController(text: '10');
  final _dripBagMlCtrl = TextEditingController(text: '100');
  String _dripUnit = 'mcg/min';
  String _dripDiluent = 'D5W';

  double get _weightKg => double.tryParse(_weightCtrl.text.trim()) ?? 0.0;

  static const List<String> _doseUnits = [
    'mg/dose',
    'g/dose',
    'mcg/dose',
    'mg/kg/day',
    'mg/kg/dose',
    'mcg/kg',
    'units/dose',
    'units/kg',
    'mcg/min',
    'mcg/kg/min',
    'mcg/hr',
    'mg/hr',
    'units/hr',
    'units/kg/hr',
  ];

  static const List<String> _maxDoseUnits = [
    'mg/day',
    'mg/dose',
    'mg/kg/day',
    'mg/kg/dose',
    'mcg/min',
    'mcg/kg/min',
    'mcg/hr',
    'mcg/dose',
    'mcg/day',
    'mg/hr',
    'units/dose',
    'units/day',
    'units/hr',
  ];

  static const List<String> _infusionRateUnits = [
    'units/kg/hr',
    'units/hr',
    'mg/hr',
    'mcg/min',
    'mcg/kg/min',
    'mcg/hr',
  ];

  static const List<String> _infusionMaxUnits = [
    'units/hr',
    'mg/hr',
    'mcg/min',
    'mcg/kg/min',
    'mcg/hr',
    'units/day',
  ];

  @override
  void initState() {
    super.initState();
    _loadUsageAndMeds();
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _dripDrugCtrl.dispose();
    _dripDoseCtrl.dispose();
    _dripBagMgCtrl.dispose();
    _dripBagMlCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsageAndMeds() async {
    await _loadDripUsageCounts();
    await _loadMeds();
  }

  Future<void> _loadDripUsageCounts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_usagePrefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final parsed = <String, int>{};
        for (final entry in decoded.entries) {
          final k = entry.key.toString();
          final v = int.tryParse(entry.value.toString()) ?? 0;
          if (k.isNotEmpty && v > 0) parsed[k] = v;
        }
        if (mounted) setState(() => _dripUsageCounts = parsed);
      }
    } catch (_) {}
  }

  Future<void> _recordDripUsage(String usageKey) async {
    final key = usageKey.trim().toLowerCase();
    if (key.isEmpty) return;
    final nextCounts = Map<String, int>.from(_dripUsageCounts);
    nextCounts[key] = (nextCounts[key] ?? 0) + 1;
    setState(() => _dripUsageCounts = nextCounts);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_usagePrefsKey, jsonEncode(nextCounts));
  }

  Future<void> _loadMeds() async {
    final meds = await LocalDbService.getMedications();
    if (!mounted) return;
    setState(() {
      _meds = meds;
      final topTen = _getTopTenMostUsedDrips();
      if (_selectedPresetId == null && topTen.isNotEmpty) {
        _applyDripPreset(topTen.first, recordUse: false);
      } else if (_selectedPresetId != null &&
          !topTen.any((p) => p.id == _selectedPresetId)) {
        _selectedPresetId = null;
      }
    });
  }

  String _formatMedDisplayName(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    return b.isEmpty ? g : '$g ($b)';
  }

  String _cleanNumber(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toString();

  bool _isBolusAndInfusionRoute(String route) {
    final lower = route.trim().toLowerCase();
    return lower.contains('bolus') && lower.contains('infusion');
  }

  bool _isInfusionRoute(String route) =>
      route.trim().toLowerCase().contains('infusion');

  bool _isRateUnit(String unitStr) {
    final lower = unitStr.trim().toLowerCase();
    return lower.endsWith('/min') || lower.endsWith('/hr');
  }

  String _getMetaTag(CustomMedication med, String prefix) {
    for (final segment in med.notes.split('|')) {
      final s = segment.trim();
      if (s.toLowerCase().startsWith(prefix.toLowerCase())) {
        return s.substring(prefix.length).trim();
      }
    }
    return '';
  }

  String _extractInfusionDuration(CustomMedication med) {
    final val = _getMetaTag(med, 'duration:');
    return val.isNotEmpty ? val : 'Continuous';
  }

  String _extractMaxDoseUnit(CustomMedication med) {
    final val = _getMetaTag(med, 'maxunit:');
    if (_maxDoseUnits.contains(val)) return val;
    if (med.doseUnit.startsWith('units')) return 'units/dose';
    if (med.doseUnit == 'mcg/min') return 'mcg/min';
    if (med.doseUnit == 'mcg/kg/min') return 'mcg/kg/min';
    if (med.doseUnit == 'mcg/hr') return 'mcg/hr';
    if (med.doseUnit == 'mg/hr') return 'mg/hr';
    return 'mg/day';
  }

  double _extractInfusionRate(CustomMedication med) =>
      double.tryParse(_getMetaTag(med, 'inf_rate:')) ?? 0.0;

  String _extractInfusionRateUnit(CustomMedication med) {
    final val = _getMetaTag(med, 'inf_unit:');
    return _infusionRateUnits.contains(val) ? val : 'units/kg/hr';
  }

  double _extractInfusionMax(CustomMedication med) =>
      double.tryParse(_getMetaTag(med, 'inf_max:')) ?? 0.0;

  String _extractInfusionMaxUnit(CustomMedication med) {
    final val = _getMetaTag(med, 'inf_max_unit:');
    return _infusionMaxUnits.contains(val) ? val : 'units/hr';
  }

  double _extractBagAmount(CustomMedication med) =>
      double.tryParse(_getMetaTag(med, 'bag_amt:')) ?? 0.0;

  double _extractBagVolumeMl(CustomMedication med) =>
      double.tryParse(_getMetaTag(med, 'bag_ml:')) ?? 0.0;

  String _extractBagDiluent(CustomMedication med) {
    final val = _getMetaTag(med, 'bag_diluent:');
    return val.isNotEmpty ? val : 'D5W';
  }

  String _baseMassUnit(String unitStr) {
    final lower = unitStr.toLowerCase();
    if (lower.startsWith('units')) return 'units';
    if (lower.startsWith('mcg')) return 'mcg';
    if (lower.startsWith('g/')) return 'g';
    return 'mg';
  }

  List<_DripPreset> _getTopTenMostUsedDrips() {
    final candidates = <_DripPreset>[];
    final seenIds = <String>{};

    for (final med in _meds) {
      if (!_isInfusionRoute(med.route)) continue;
      final isBolusInf = _isBolusAndInfusionRoute(med.route);
      final rateVal = isBolusInf ? _extractInfusionRate(med) : med.doseValue;
      final rawUnit = isBolusInf ? _extractInfusionRateUnit(med) : med.doseUnit;
      if (rateVal <= 0) continue;

      final bagAmt = _extractBagAmount(med);
      final bagMl = _extractBagVolumeMl(med);
      final dil = _extractBagDiluent(med);
      final title = _formatMedDisplayName(med);
      final massUnit = _baseMassUnit(rawUnit);
      final bagUnitShort = massUnit == 'units' ? 'units' : 'mg';
      final mixName = (bagAmt > 0 && bagMl > 0)
          ? '$title (${_cleanNumber(bagAmt)}$bagUnitShort + ${_cleanNumber(bagMl)}cc $dil)'
          : title;

      final id = med.id.isNotEmpty ? med.id : mixName.toLowerCase();
      if (!seenIds.add(id)) continue;

      final mappedUnit = [
        'mcg/kg/min',
        'mcg/min',
        'mcg/hr',
        'mg/hr',
        'Units/hr'
      ].firstWhere(
        (u) => u.toLowerCase() == rawUnit.toLowerCase(),
        orElse: () => rawUnit.toLowerCase().contains('unit')
            ? 'Units/hr'
            : rawUnit.toLowerCase().contains('mg')
                ? 'mg/hr'
                : 'mcg/min',
      );

      final count = _dripUsageCounts[id] ??
          _dripUsageCounts[mixName.toLowerCase()] ??
          0;
      final label = (bagAmt > 0 && bagMl > 0)
          ? '$title (${_cleanNumber(bagAmt)}$bagUnitShort/${_cleanNumber(bagMl)}cc $dil) • ${count}x'
          : '$title (${_cleanNumber(rateVal)} $rawUnit) • ${count}x';

      candidates.add(_DripPreset(
        id: id,
        label: label,
        mixName: mixName,
        drugAmt: bagAmt > 0 ? bagAmt : (med.stockMg > 0 ? med.stockMg : 10),
        volMl: bagMl > 0 ? bagMl : 100,
        defaultDose: rateVal,
        unit: mappedUnit,
        diluent: dil == 'PNSS' ? 'PNSS' : 'D5W',
      ));
    }

    candidates.sort((a, b) {
      final countA =
          _dripUsageCounts[a.id] ?? _dripUsageCounts[a.mixName.toLowerCase()] ?? 0;
      final countB =
          _dripUsageCounts[b.id] ?? _dripUsageCounts[b.mixName.toLowerCase()] ?? 0;
      if (countB != countA) return countB.compareTo(countA);
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });

    return candidates.take(10).toList();
  }

  void _applyDripPreset(_DripPreset preset, {bool recordUse = true}) {
    setState(() {
      _selectedPresetId = preset.id;
      _dripDrugCtrl.text = preset.mixName;
      _dripBagMgCtrl.text = _cleanNumber(preset.drugAmt);
      _dripBagMlCtrl.text = _cleanNumber(preset.volMl);
      _dripDoseCtrl.text = _cleanNumber(preset.defaultDose);
      _dripUnit = preset.unit;
      _dripDiluent = preset.diluent;
    });
    if (recordUse) {
      _recordDripUsage(preset.id);
    }
  }

  String _extractCleanNotes(CustomMedication med) {
    const reservedPrefixes = [
      'duration:',
      'maxunit:',
      'inf_rate:',
      'inf_unit:',
      'inf_max:',
      'inf_max_unit:',
      'bag_amt:',
      'bag_ml:',
      'bag_diluent:',
    ];
    return med.notes
        .split('|')
        .map((s) => s.trim())
        .where((s) =>
            s.isNotEmpty &&
            !reservedPrefixes.any((p) => s.toLowerCase().startsWith(p)))
        .join(' | ');
  }

  String _buildMetadataNotes({
    required bool isInfusion,
    required bool isBolusInfusion,
    required String duration,
    required String maxUnit,
    required double infRate,
    required String infUnit,
    required double infMax,
    required String infMaxUnit,
    required double bagAmt,
    required double bagMl,
    required String bagDiluent,
    required String userNotes,
  }) {
    final parts = <String>[];
    if (isInfusion) {
      parts.add(
          'duration:${duration.trim().isEmpty ? "Continuous" : duration.trim()}');
    }
    parts.add('maxunit:$maxUnit');
    if (isBolusInfusion && infRate > 0) {
      parts.add('inf_rate:${_cleanNumber(infRate)}');
      parts.add('inf_unit:$infUnit');
      if (infMax > 0) {
        parts.add('inf_max:${_cleanNumber(infMax)}');
        parts.add('inf_max_unit:$infMaxUnit');
      }
    }
    if (isInfusion && bagAmt > 0 && bagMl > 0) {
      parts.add('bag_amt:${_cleanNumber(bagAmt)}');
      parts.add('bag_ml:${_cleanNumber(bagMl)}');
      parts.add(
          'bag_diluent:${bagDiluent.trim().isEmpty ? "D5W" : bagDiluent.trim()}');
    }
    if (userNotes.trim().isNotEmpty) parts.add(userNotes.trim());
    return parts.join(' | ');
  }

  double _computeDripCcPerHr({
    required double effectiveRate,
    required String rateUnit,
    required double bagAmt,
    required double bagMl,
  }) {
    if (bagAmt <= 0 || bagMl <= 0 || effectiveRate <= 0) return 0.0;
    final lower = rateUnit.toLowerCase();
    double amtPerHr = lower.endsWith('/min') ? effectiveRate * 60.0 : effectiveRate;
    double bagAmtInRateUnit =
        (lower.startsWith('mcg') && bagAmt <= 500) ? bagAmt * 1000.0 : bagAmt;
    return (amtPerHr / bagAmtInRateUnit) * bagMl;
  }

  double _resolveEffectiveMaxDaily(CustomMedication med, String maxUnit) {
    final rawMax = med.maxDailyMg;
    if (rawMax <= 0) return 0.0;
    final div = med.dividesPerDay > 0 ? med.dividesPerDay : 1;

    switch (maxUnit) {
      case 'mg/dose':
      case 'mcg/dose':
      case 'units/dose':
        return rawMax * div;
      case 'mg/kg/day':
        return _weightKg > 0 ? rawMax * _weightKg : rawMax;
      case 'mg/kg/dose':
        return _weightKg > 0 ? (rawMax * _weightKg) * div : rawMax * div;
      default:
        return rawMax;
    }
  }

  _ComputedMedResult _computeMedicationDose(
      CustomMedication med, String displayName) {
    final isBolusInfusion = _isBolusAndInfusionRoute(med.route);
    final isInfusion = _isInfusionRoute(med.route);
    final isRate = _isRateUnit(med.doseUnit);
    final duration = _extractInfusionDuration(med);
    final maxUnit = _extractMaxDoseUnit(med);
    final massUnit = _baseMassUnit(med.doseUnit);
    final div = med.dividesPerDay > 0 ? med.dividesPerDay : 1;

    if (isBolusInfusion) {
      final isBolusPerKg = med.doseUnit.toLowerCase().contains('/kg');
      final rawBolus = isBolusPerKg
          ? (_weightKg > 0 ? med.doseValue * _weightKg : 0.0)
          : med.doseValue;
      final bolusCap = med.maxDailyMg;
      final bolusExceeded = bolusCap > 0 && rawBolus > bolusCap;
      final finalBolus = bolusExceeded ? bolusCap : rawBolus;
      final bolusVolMl =
          med.stockMg > 0 ? (finalBolus / med.stockMg) * med.stockMl : 0.0;
      final bolusValStr =
          _cleanNumber(double.parse(finalBolus.toStringAsFixed(1)));
      final bolusCapNote = bolusExceeded
          ? ' [capped at Max ${_cleanNumber(bolusCap)} $massUnit]'
          : '';
      final bolusOrderLine =
          '$displayName: $bolusValStr $massUnit IV Push bolus$bolusCapNote';

      final infRate = _extractInfusionRate(med);
      final infUnit = _extractInfusionRateUnit(med);
      final infMax = _extractInfusionMax(med);
      final infMaxUnit = _extractInfusionMaxUnit(med);
      final infMassUnit = _baseMassUnit(infUnit);
      final isInfPerKg = infUnit.toLowerCase().contains('/kg');

      if (infRate <= 0) {
        return _ComputedMedResult(
          singleDoseValue: finalBolus,
          massUnit: massUnit,
          volumeMlPerDose: bolusVolMl,
          exceedsMax: bolusExceeded,
          maxUnit: maxUnit,
          isInfusion: true,
          isBolusInfusion: true,
          infusionDuration: duration,
          customHeadline: 'Bolus: $bolusValStr $massUnit IVP',
          formattedOrderLine: bolusOrderLine,
        );
      }

      final double rawInf = isInfPerKg
          ? (_weightKg > 0 ? infRate * _weightKg : 0.0)
          : infRate;
      final infExceeded = infMax > 0 && rawInf > infMax;
      final finalInf = infExceeded ? infMax : rawInf;
      final outRateUnit = isInfPerKg
          ? infUnit.replaceFirst(RegExp(r'/kg', caseSensitive: false), '')
          : infUnit;

      final bagAmt = _extractBagAmount(med);
      final bagMl = _extractBagVolumeMl(med);
      final bagDil = _extractBagDiluent(med);
      final double ccPerHr = _computeDripCcPerHr(
        effectiveRate: finalInf,
        rateUnit: outRateUnit,
        bagAmt: bagAmt,
        bagMl: bagMl,
      );

      final infValStr =
          _cleanNumber(double.parse(finalInf.toStringAsFixed(1)));
      final bagUnitLabel = infMassUnit == 'units' ? 'units' : 'mg';
      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${_cleanNumber(bagAmt)} $bagUnitLabel + ${_cleanNumber(bagMl)}cc $bagDil)'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final infMaxLabel =
          infMax > 0 ? ' [Max ${_cleanNumber(infMax)} $infMaxUnit]' : '';
      final infOrderLine =
          '$displayName Drip$bagLabel: Start at $infValStr $outRateUnit$ccLabel continuous IV infusion$infMaxLabel for $duration';

      return _ComputedMedResult(
        singleDoseValue: finalBolus,
        massUnit: massUnit,
        volumeMlPerDose: bolusVolMl,
        exceedsMax: bolusExceeded || infExceeded,
        maxUnit: maxUnit,
        isInfusion: true,
        isBolusInfusion: true,
        infusionDuration: duration,
        customHeadline:
            'Bolus: $bolusValStr $massUnit IVP  ->  Infusion: $infValStr $outRateUnit${ccPerHr > 0 ? " (${ccPerHr.toStringAsFixed(1)} cc/hr)" : ""}',
        formattedOrderLine: '$bolusOrderLine\n$infOrderLine',
      );
    }

    if (isRate) {
      final isPerKg = med.doseUnit.toLowerCase().contains('/kg');
      final rawRate = isPerKg
          ? (_weightKg > 0 ? med.doseValue * _weightKg : 0.0)
          : med.doseValue;
      final capVal = med.maxDailyMg;
      final exceedsMax = capVal > 0 && rawRate > capVal;
      final finalRate = exceedsMax ? capVal : rawRate;
      final outRateUnit = isPerKg
          ? med.doseUnit.replaceFirst(RegExp(r'/kg', caseSensitive: false), '')
          : med.doseUnit;

      final bagAmt = _extractBagAmount(med);
      final bagMl = _extractBagVolumeMl(med);
      final bagDil = _extractBagDiluent(med);
      final double ccPerHr = _computeDripCcPerHr(
        effectiveRate: finalRate,
        rateUnit: outRateUnit,
        bagAmt: bagAmt,
        bagMl: bagMl,
      );

      final valStr = _cleanNumber(double.parse(finalRate.toStringAsFixed(2)));
      final bagUnitLabel = massUnit == 'units' ? 'units' : 'mg';
      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${_cleanNumber(bagAmt)} $bagUnitLabel + ${_cleanNumber(bagMl)}cc $bagDil)'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final maxLabel =
          capVal > 0 ? ' [Max ${_cleanNumber(capVal)} $maxUnit]' : '';
      final durLabel = duration.isNotEmpty ? ' — $duration' : '';

      final headline = ccPerHr > 0
          ? 'Start at $valStr $outRateUnit (${ccPerHr.toStringAsFixed(1)} cc/hr)'
          : 'Start at $valStr $outRateUnit IV Infusion';
      final orderLine =
          '$displayName$bagLabel: Start at $valStr $outRateUnit$ccLabel IV infusion$maxLabel$durLabel';

      return _ComputedMedResult(
        singleDoseValue: finalRate,
        massUnit: outRateUnit,
        volumeMlPerDose: ccPerHr,
        exceedsMax: exceedsMax,
        maxUnit: maxUnit,
        isInfusion: true,
        isBolusInfusion: false,
        infusionDuration: duration,
        customHeadline: headline,
        formattedOrderLine: orderLine.replaceAll(RegExp(r'\s+'), ' ').trim(),
      );
    }

    final isPerKg = med.doseUnit.toLowerCase().contains('/kg');
    final isPerDay = med.doseUnit.toLowerCase().endsWith('/day');
    final effectiveMaxDaily = _resolveEffectiveMaxDaily(med, maxUnit);

    if (!isPerKg) {
      double singleDoseVal =
          med.doseUnit == 'g/dose' ? med.doseValue * 1000.0 : med.doseValue;
      final totalDailyVal = singleDoseVal * div;
      final exceedsMax =
          effectiveMaxDaily > 0 && totalDailyVal > effectiveMaxDaily;
      if (exceedsMax) singleDoseVal = effectiveMaxDaily / div;

      final volumeMlPerDose =
          med.stockMg > 0 ? (singleDoseVal / med.stockMg) * med.stockMl : 0.0;
      final cleanVal = (med.doseUnit == 'g/dose' && !exceedsMax)
          ? _cleanNumber(med.doseValue)
          : _cleanNumber(double.parse(singleDoseVal.toStringAsFixed(1)));
      final unitShort =
          (med.doseUnit == 'g/dose' && !exceedsMax) ? 'g' : massUnit;
      final freqPart =
          med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';
      final orderLine = isInfusion
          ? '$displayName: $cleanVal $unitShort IV as an infusion to run for $duration$freqPart'
          : '$displayName: $cleanVal $unitShort ${med.route.trim()}$freqPart';

      return _ComputedMedResult(
        singleDoseValue: singleDoseVal,
        massUnit: massUnit,
        volumeMlPerDose: volumeMlPerDose,
        exceedsMax: exceedsMax,
        maxUnit: maxUnit,
        isInfusion: isInfusion,
        isBolusInfusion: false,
        infusionDuration: duration,
        formattedOrderLine: orderLine.replaceAll(RegExp(r'\s+'), ' ').trim(),
      );
    }

    final routeLower = med.route.toLowerCase();
    final shortRoute = routeLower.contains('iv') ||
            routeLower.contains('vial') ||
            routeLower.contains('push') ||
            routeLower.contains('infusion')
        ? 'IV'
        : med.route.trim();

    if (massUnit == 'units' || massUnit == 'mcg') {
      final rawTotal = _weightKg > 0 ? med.doseValue * _weightKg : 0.0;
      double perDoseVal = isPerDay ? (rawTotal / div) : rawTotal;
      final totalDailyVal = perDoseVal * div;
      final exceedsMax =
          effectiveMaxDaily > 0 && totalDailyVal > effectiveMaxDaily;
      if (exceedsMax) perDoseVal = effectiveMaxDaily / div;
      final volMl =
          med.stockMg > 0 ? (perDoseVal / med.stockMg) * med.stockMl : 0.0;
      final cleanVal =
          _cleanNumber(double.parse(perDoseVal.toStringAsFixed(1)));
      final freqPart =
          med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';
      final orderLine = isInfusion
          ? '$displayName: $cleanVal $massUnit IV as an infusion to run for $duration$freqPart'
          : '$displayName: $cleanVal $massUnit $shortRoute$freqPart';

      return _ComputedMedResult(
        singleDoseValue: perDoseVal,
        massUnit: massUnit,
        volumeMlPerDose: volMl,
        exceedsMax: exceedsMax,
        maxUnit: maxUnit,
        isInfusion: isInfusion,
        isBolusInfusion: false,
        infusionDuration: duration,
        formattedOrderLine: orderLine.replaceAll(RegExp(r'\s+'), ' ').trim(),
      );
    }

    final calc = DoseCalculatorService.calculateWeightDose(
      drugName: displayName,
      weightKg: _weightKg,
      doseValue: med.doseValue,
      isPerDay: isPerDay,
      dividesPerDay: div,
      frequencyLabel: med.frequency,
      stockMg: med.stockMg,
      stockMl: med.stockMl,
      maxDailyMg: effectiveMaxDaily > 0 ? effectiveMaxDaily : 9999999.0,
      routeLabel: shortRoute,
    );

    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';
    final orderLine = isInfusion
        ? '$displayName: ${_cleanNumber(double.parse(calc.singleDoseMg.toStringAsFixed(1)))} mg IV as an infusion to run for $duration$freqPart'
        : calc.formattedOrderLine;

    return _ComputedMedResult(
      singleDoseValue: calc.singleDoseMg,
      massUnit: 'mg',
      volumeMlPerDose: calc.volumeMlPerDose,
      exceedsMax: calc.exceedsAdultMax,
      maxUnit: maxUnit,
      isInfusion: isInfusion,
      isBolusInfusion: false,
      infusionDuration: duration,
      formattedOrderLine: orderLine,
    );
  }

  Future<void> _showMedicationEditorDialog({CustomMedication? existing}) async {
    final genericCtrl = TextEditingController(text: existing?.genericName ?? '');
    final brandCtrl = TextEditingController(text: existing?.brandName ?? '');
    final routeCtrl =
        TextEditingController(text: existing?.route ?? 'IV Infusion');
    final doseCtrl = TextEditingController(
        text: existing != null ? _cleanNumber(existing.doseValue) : '5');
    final durationCtrl = TextEditingController(
        text: existing != null
            ? _extractInfusionDuration(existing)
            : 'Continuous (titrate q5min)');
    final freqCtrl =
        TextEditingController(text: existing?.frequency ?? 'Continuous');
    final dividesCtrl = TextEditingController(
        text: existing != null ? existing.dividesPerDay.toString() : '1');
    final stockMgCtrl = TextEditingController(
        text: existing != null ? _cleanNumber(existing.stockMg) : '1000');
    final stockMlCtrl = TextEditingController(
        text: existing != null ? _cleanNumber(existing.stockMl) : '1');
    final maxMgCtrl = TextEditingController(
        text: existing != null ? _cleanNumber(existing.maxDailyMg) : '200');
    final infRateCtrl = TextEditingController(
        text: existing != null && _extractInfusionRate(existing) > 0
            ? _cleanNumber(_extractInfusionRate(existing))
            : '12');
    final infMaxCtrl = TextEditingController(
        text: existing != null && _extractInfusionMax(existing) > 0
            ? _cleanNumber(_extractInfusionMax(existing))
            : '1000');
    final bagAmtCtrl = TextEditingController(
        text: existing != null && _extractBagAmount(existing) > 0
            ? _cleanNumber(_extractBagAmount(existing))
            : '');
    final bagMlCtrl = TextEditingController(
        text: existing != null && _extractBagVolumeMl(existing) > 0
            ? _cleanNumber(_extractBagVolumeMl(existing))
            : '');
    String bagDiluent =
        existing != null ? _extractBagDiluent(existing) : 'D5W';
    final contraCtrl = TextEditingController(
        text: existing?.contraindications.join(', ') ?? '');
    final refNotesCtrl = TextEditingController(
        text: existing != null ? _extractCleanNotes(existing) : '');

    final routePresets = [
      'IV Infusion',
      'IV Bolus + Infusion',
      'IV Push',
      'Syrup/Suspension',
      'Vial',
      'Tablet/Capsule',
      'IM',
      'SubQ',
      'Nebulization',
    ];

    String doseUnit =
        _doseUnits.contains(existing?.doseUnit) ? existing!.doseUnit : 'mcg/min';
    String maxDoseUnit =
        existing != null ? _extractMaxDoseUnit(existing) : 'mcg/min';
    String infRateUnit = existing != null
        ? _extractInfusionRateUnit(existing)
        : 'units/kg/hr';
    String infMaxUnit =
        existing != null ? _extractInfusionMaxUnit(existing) : 'units/hr';
    String ageGroup = existing?.ageGroup ?? 'Adult';
    bool isEmergency = existing?.isEmergency ?? true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final routeLower = routeCtrl.text.trim().toLowerCase();
          final isBolusInfusion =
              routeLower.contains('bolus') && routeLower.contains('infusion');
          final isInfusion = routeLower.contains('infusion');
          final isSyrup = routeLower.contains('syrup') ||
              routeLower.contains('suspension');
          final isTabletCap = routeLower.contains('tablet') ||
              routeLower.contains('capsule') ||
              routeLower == 'po';

          return AlertDialog(
            title: Text(existing == null
                ? 'Add Medication (Manual)'
                : 'Edit Medication'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                      controller: genericCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Generic Name (Required)')),
                  const SizedBox(height: 8),
                  TextField(
                      controller: brandCtrl,
                      decoration: const InputDecoration(
                          labelText:
                              'Brand Name (Optional — leave blank if none)')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEmergency
                          ? 'STAT / Emergency Med'
                          : 'Routine / Maintenance Med',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    value: isEmergency,
                    onChanged: (v) => setDialogState(() => isEmergency = v),
                  ),
                  DropdownButtonFormField<String>(
                    value: ageGroup,
                    items: ['Pediatric', 'Adult', 'Both']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => ageGroup = v ?? 'Adult'),
                    decoration: const InputDecoration(labelText: 'Population'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: routeCtrl,
                    onChanged: (val) => setDialogState(() {
                      if (!val.toLowerCase().contains('syrup') &&
                          !val.toLowerCase().contains('suspension')) {
                        stockMlCtrl.text = '1';
                      }
                    }),
                    decoration: InputDecoration(
                      labelText: 'Route / Mode of Administration',
                      hintText:
                          'e.g., IV Infusion, IV Bolus + Infusion, IV Push, PO',
                      suffixIcon: routeCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                routeCtrl.clear();
                                setDialogState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: routePresets.map((preset) {
                      final selected = routeCtrl.text.trim().toLowerCase() ==
                          preset.toLowerCase();
                      return ChoiceChip(
                        label:
                            Text(preset, style: const TextStyle(fontSize: 11)),
                        selected: selected,
                        onSelected: (_) => setDialogState(() {
                          routeCtrl.text = preset;
                          if (preset != 'Syrup/Suspension') stockMlCtrl.text = '1';
                          if (preset == 'IV Bolus + Infusion') {
                            doseUnit = 'units/kg';
                            maxDoseUnit = 'units/dose';
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  if (isBolusInfusion)
                    const Text('STEP 1 — INITIAL / BOLUS DOSE:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                            color: ClinicalColors.emergencyRed)),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: doseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                            labelText: isBolusInfusion ? 'Bolus Dose' : 'Dose'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: doseUnit,
                        items: _doseUnits
                            .map((e) =>
                                DropdownMenuItem(value: e, child: Text(e)))
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => doseUnit = v ?? 'mg/dose'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: maxMgCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                            labelText:
                                isBolusInfusion ? 'Bolus Max Dose' : 'Max Dose'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: maxDoseUnit,
                        items: _maxDoseUnits
                            .map((e) =>
                                DropdownMenuItem(value: e, child: Text(e)))
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => maxDoseUnit = v ?? 'mg/day'),
                      ),
                    ),
                  ]),
                  if (isBolusInfusion) ...[
                    const Divider(height: 18),
                    const Text('STEP 2 — FOLLOWED BY MAINTENANCE INFUSION:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                            color: ClinicalColors.normalGreen)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: infRateCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'Infusion Rate'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: infRateUnit,
                          items: _infusionRateUnits
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setDialogState(
                              () => infRateUnit = v ?? 'units/kg/hr'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: infMaxCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                              labelText: 'Infusion Max Rate'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: infMaxUnit,
                          items: _infusionMaxUnits
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setDialogState(
                              () => infMaxUnit = v ?? 'units/hr'),
                        ),
                      ),
                    ]),
                  ],
                  if (isInfusion) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: bagAmtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Bag Drug (mg/units, opt)',
                            hintText: 'e.g., 10 or 50',
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: bagMlCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Bag Vol (mL, opt)',
                            hintText: 'e.g., 100 or 250',
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: bagDiluent,
                          items: ['D5W', 'PNSS']
                              .map((d) =>
                                  DropdownMenuItem(value: d, child: Text(d)))
                              .toList(),
                          onChanged: (v) =>
                              setDialogState(() => bagDiluent = v ?? 'D5W'),
                          decoration: const InputDecoration(labelText: 'Diluent'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    TextField(
                      controller: durationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Infusion Time / Duration (Required)',
                        hintText: 'e.g., Continuous (titrate q5min), 1hr',
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: freqCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Frequency (Optional)',
                          hintText: 'e.g., Continuous, q24hrs, STAT',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: dividesCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Doses / Day'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (isInfusion && !isBolusInfusion)
                    const SizedBox.shrink()
                  else if (isSyrup)
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: stockMgCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'Syrup mg'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: stockMlCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'Per mL'),
                        ),
                      ),
                    ])
                  else
                    TextField(
                      controller: stockMgCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: isTabletCap
                              ? 'Tablet / Capsule Strength (mg)'
                              : 'Vial / Strength (mg or units)'),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: contraCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Contraindications (comma-separated)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: refNotesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                        labelText: 'Notes / Dilution Instructions'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  if (genericCtrl.text.trim().isEmpty) return;
                  final finalRoute = routeCtrl.text.trim().isEmpty
                      ? 'IV Push'
                      : routeCtrl.text.trim();
                  if (isSyrup &&
                      ((double.tryParse(stockMlCtrl.text.trim()) ?? 0) <= 0)) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content:
                          Text('Please enter mg and Per mL for Syrup/Suspension.'),
                      backgroundColor: ClinicalColors.emergencyRed,
                    ));
                    return;
                  }
                  final effectiveMl = isSyrup
                      ? (double.tryParse(stockMlCtrl.text.trim()) ?? 5.0)
                      : 1.0;

                  final combinedNotes = _buildMetadataNotes(
                    isInfusion: isInfusion,
                    isBolusInfusion: isBolusInfusion,
                    duration: durationCtrl.text,
                    maxUnit: maxDoseUnit,
                    infRate: double.tryParse(infRateCtrl.text.trim()) ?? 0.0,
                    infUnit: infRateUnit,
                    infMax: double.tryParse(infMaxCtrl.text.trim()) ?? 0.0,
                    infMaxUnit: infMaxUnit,
                    bagAmt: double.tryParse(bagAmtCtrl.text.trim()) ?? 0.0,
                    bagMl: double.tryParse(bagMlCtrl.text.trim()) ?? 0.0,
                    bagDiluent: bagDiluent,
                    userNotes: refNotesCtrl.text,
                  );

                  final rLower = finalRoute.toLowerCase();
                  final med = CustomMedication(
                    id: existing?.id ?? const Uuid().v4(),
                    genericName: genericCtrl.text.trim(),
                    brandName: brandCtrl.text.trim(),
                    ageGroup: ageGroup,
                    route: finalRoute,
                    doseValue: double.tryParse(doseCtrl.text) ?? 5.0,
                    doseUnit: doseUnit,
                    frequency: freqCtrl.text.trim(),
                    dividesPerDay: int.tryParse(dividesCtrl.text) ?? 1,
                    maxDailyMg: double.tryParse(maxMgCtrl.text) ?? 200.0,
                    stockMg: double.tryParse(stockMgCtrl.text) ?? 1000.0,
                    stockMl: effectiveMl,
                    diluent: rLower.contains('iv') ||
                            rLower.contains('vial') ||
                            rLower.contains('infusion')
                        ? bagDiluent
                        : 'PO',
                    isEmergency: isEmergency,
                    contraindications: contraCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(),
                    notes: combinedNotes,
                    updatedAt: DateTime.now().toUtc().toIso8601String(),
                  );
                  await LocalDbService.upsertMedication(med);
                  await _loadMeds();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Save Drug' : 'Update Drug'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maintCcHr =
        DoseCalculatorService.calculateHollidaySegarCcHr(_weightKg);
    final dripRes = DoseCalculatorService.calculateInfusionDrip(
      drugName: _dripDrugCtrl.text,
      weightKg: _weightKg,
      desiredDose: double.tryParse(_dripDoseCtrl.text) ?? 0.1,
      doseUnit: _dripUnit,
      bagDrugMgOrUnits: double.tryParse(_dripBagMgCtrl.text) ?? 8.0,
      bagVolumeMl: double.tryParse(_dripBagMlCtrl.text) ?? 100.0,
      diluentName: _dripDiluent,
    );

    final topTenDrips = _getTopTenMostUsedDrips();
    final filteredMeds = _meds.where((m) {
      if (_ageFilter == 'All') return true;
      return m.ageGroup == _ageFilter || m.ageGroup == 'Both';
    }).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showMedicationEditorDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Medication'),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: ClinicalColors.subtleBorder)),
            ),
            child: Row(children: [
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _weightCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Weight (kg)', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ClinicalColors.normalGreen.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: ClinicalColors.normalGreen.withOpacity(0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '4-2-1 Maintenance: ${maintCcHr.toStringAsFixed(1)} cc/hr',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: ClinicalColors.normalGreen)),
                      Text(
                        '24h Total: ${(maintCcHr * 24).toInt()} mL/day | Bolus (10 mL/kg): ${(_weightKg * 10).toInt()} cc',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      const Text(
                        'Guardrail: Verify dose, route & AKI/CKD eGFR adjustment before ordering.',
                        style: TextStyle(
                            fontSize: 11, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ),
              ),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('CONTINUOUS IV DRIP CALCULATOR (cc/hr)',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                color: ClinicalColors.emergencyRed)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: topTenDrips
                                  .any((p) => p.id == _selectedPresetId)
                              ? _selectedPresetId
                              : null,
                          isDense: true,
                          decoration: InputDecoration(
                            labelText: topTenDrips.isEmpty
                                ? 'Top 10 Most Used IV Drips (Add IV infusions in Med Bank)'
                                : 'Top 10 Most Used IV Drips (Sorted by Frequency)',
                            isDense: true,
                          ),
                          items: topTenDrips
                              .map((p) => DropdownMenuItem<String>(
                                    value: p.id,
                                    child: Text(p.label,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12)),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            final match = topTenDrips
                                .where((p) => p.id == val)
                                .firstOrNull;
                            if (match != null) _applyDripPreset(match);
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _dripDrugCtrl,
                              onChanged: (_) =>
                                  setState(() => _selectedPresetId = null),
                              decoration: const InputDecoration(
                                  labelText: 'Drip Mix', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _dripDoseCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                  labelText: 'Dose', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _dripUnit,
                              isDense: true,
                              items: [
                                'mcg/kg/min',
                                'mcg/min',
                                'mcg/hr',
                                'mg/hr',
                                'Units/hr'
                              ]
                                  .map((u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(u,
                                          style:
                                              const TextStyle(fontSize: 11))))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _dripUnit = v ?? 'mcg/kg/min'),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: TextField(
                              controller: _dripBagMgCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) =>
                                  setState(() => _selectedPresetId = null),
                              decoration: const InputDecoration(
                                  labelText: 'Drug in Bag', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _dripBagMlCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) =>
                                  setState(() => _selectedPresetId = null),
                              decoration: const InputDecoration(
                                  labelText: 'Total Vol (mL)', isDense: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _dripDiluent,
                              isDense: true,
                              items: ['PNSS', 'D5W']
                                  .map((d) => DropdownMenuItem(
                                      value: d, child: Text(d)))
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _dripDiluent = v ?? 'PNSS';
                                _selectedPresetId = null;
                              }),
                              decoration:
                                  const InputDecoration(labelText: 'Diluent'),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color:
                                ClinicalColors.emergencyRed.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${dripRes.rateCcPerHour.toStringAsFixed(1)} cc/hr',
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: ClinicalColors.emergencyRed,
                                    ),
                                  ),
                                  Text(
                                    'Microdrip: ${dripRes.rateGttsPerMin.toStringAsFixed(0)} gtts/min',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: ClinicalColors.emergencyRed,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  final activeKey = _selectedPresetId ??
                                      _dripDrugCtrl.text.trim().toLowerCase();
                                  _recordDripUsage(activeKey);
                                  widget.onInsertOrderLine(
                                      dripRes.formattedOrderLine,
                                      isEmergency: true);
                                },
                                icon: const Icon(Icons.add_task, size: 16),
                                label: const Text('Insert STAT'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: ['All', 'Pediatric', 'Adult'].map((grp) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(grp),
                        selected: _ageFilter == grp,
                        onSelected: (_) => setState(() => _ageFilter = grp),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                ...filteredMeds
                    .where((m) => !m.route.toLowerCase().contains('drip'))
                    .map(
                  (med) {
                    final displayName = _formatMedDisplayName(med);
                    final calc = _computeMedicationDose(med, displayName);
                    final accentColor = med.isEmergency
                        ? ClinicalColors.emergencyRed
                        : ClinicalColors.normalGreen;
                    final routeLower = med.route.toLowerCase();
                    final isSyrup = routeLower.contains('syrup') ||
                        routeLower.contains('suspension');
                    final isTabletCap = routeLower.contains('tablet') ||
                        routeLower.contains('capsule') ||
                        routeLower == 'po';

                    final stockSummary = calc.isBolusInfusion || calc.isInfusion
                        ? 'Duration: ${calc.infusionDuration}'
                        : (isSyrup
                            ? 'Stock: ${med.stockMg} mg / ${med.stockMl} mL'
                            : 'Stock: ${med.stockMg} ${calc.massUnit} (${med.route})');

                    final doseBadgeText =
                        (med.doseUnit == 'mg/dose' || med.doseUnit == 'g/dose')
                            ? '${_cleanNumber(med.doseValue)} ${med.doseUnit.replaceAll('/dose', '')} (${med.doseUnit})'
                            : '${_cleanNumber(med.doseValue)} ${med.doseUnit}';

                    final maxSummary = med.maxDailyMg > 0
                        ? ' • Max: ${_cleanNumber(med.maxDailyMg)} ${calc.maxUnit}'
                        : '';
                    final cleanNotes = _extractCleanNotes(med);

                    final String actionSummary;
                    if (calc.customHeadline != null) {
                      actionSummary = calc.customHeadline!;
                    } else if (calc.isInfusion) {
                      actionSummary =
                          'Give ${_cleanNumber(double.parse(calc.singleDoseValue.toStringAsFixed(1)))} ${calc.massUnit} IV as an infusion to run for ${calc.infusionDuration}';
                    } else if (isTabletCap) {
                      actionSummary =
                          'Give ${_cleanNumber(double.parse(calc.singleDoseValue.toStringAsFixed(1)))} ${calc.massUnit}';
                    } else {
                      actionSummary =
                          'Give ${calc.volumeMlPerDose.toStringAsFixed(1)} mL (${_cleanNumber(double.parse(calc.singleDoseValue.toStringAsFixed(1)))} ${calc.massUnit})';
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(displayName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5)),
                                ),
                                IconButton(
                                  tooltip: 'Edit Medication',
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () =>
                                      _showMedicationEditorDialog(existing: med),
                                ),
                                IconButton(
                                  tooltip: 'Delete Medication',
                                  icon: const Icon(Icons.delete_outline,
                                      size: 18,
                                      color: ClinicalColors.emergencyRed),
                                  onPressed: () async {
                                    await LocalDbService.deleteMedication(
                                        med.id);
                                    await _loadMeds();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$doseBadgeText • ${med.ageGroup} • ${med.route} • $stockSummary$maxSummary',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (cleanNotes.isNotEmpty)
                              Text(
                                cleanNotes,
                                style: const TextStyle(
                                    fontSize: 11, fontStyle: FontStyle.italic),
                              ),
                            if (med.contraindications.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Contraindications: ${med.contraindications.join("; ")}',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: ClinicalColors.emergencyRed,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          actionSummary,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: accentColor,
                                          ),
                                        ),
                                        if (med.frequency.trim().isNotEmpty ||
                                            calc.exceedsMax)
                                          Text(
                                            '${med.frequency.trim().isNotEmpty ? "Frequency: ${med.frequency}" : ""}${calc.exceedsMax ? " (Capped at Max ${_cleanNumber(med.maxDailyMg)} ${calc.maxUnit})" : ""}',
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: accentColor,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () {
                                      for (final line in calc
                                          .formattedOrderLine
                                          .split('\n')) {
                                        if (line.trim().isNotEmpty) {
                                          widget.onInsertOrderLine(line.trim(),
                                              isEmergency: med.isEmergency);
                                        }
                                      }
                                    },
                                    child: const Text('+ Order'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComputedMedResult {
  final double singleDoseValue;
  final String massUnit;
  final double volumeMlPerDose;
  final bool exceedsMax;
  final String maxUnit;
  final bool isInfusion;
  final bool isBolusInfusion;
  final String infusionDuration;
  final String? customHeadline;
  final String formattedOrderLine;

  const _ComputedMedResult({
    required this.singleDoseValue,
    required this.massUnit,
    required this.volumeMlPerDose,
    required this.exceedsMax,
    required this.maxUnit,
    required this.isInfusion,
    required this.isBolusInfusion,
    required this.infusionDuration,
    this.customHeadline,
    required this.formattedOrderLine,
  });
}

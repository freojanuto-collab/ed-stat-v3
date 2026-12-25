import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../models/order_set_model.dart';
import '../models/saved_patient_order_model.dart';
import '../services/clinical_safety_service.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';
import 'manual_order_builder_screen.dart';
import 'pdf_preview_screen.dart';

enum _LabUnit { poct, laboratory, radiology, respiratory }

class ActivePatientScreen extends StatefulWidget {
  final DoctorOrderSet? orderSet;
  final SavedPatientOrder? savedPatientOrder;
  final Function(DoctorOrderSet) onOrderUpdated;

  const ActivePatientScreen({
    super.key,
    required this.orderSet,
    this.savedPatientOrder,
    required this.onOrderUpdated,
  });

  @override
  State<ActivePatientScreen> createState() => _ActivePatientScreenState();
}

class _ActivePatientScreenState extends State<ActivePatientScreen>
    with WidgetsBindingObserver {
  final _facilityCtrl = TextEditingController(text: 'DOCTORS ORDER');
  final _nameCtrl = TextEditingController();
  final _ageSexCtrl = TextEditingController();
  final _roomCtrl = TextEditingController(text: 'ER / CCU');
  final _dispositionCtrl = TextEditingController(text: 'Admit');
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _egfrCtrl = TextEditingController();
  late TextEditingController _dateTimeCtrl;

  final _doctorNameCtrl =
      TextEditingController(text: 'FREOMEL RYAN E. JANUTO, MD');
  final _licenseCtrl = TextEditingController(text: '145966');
  final _admittingDrCtrl = TextEditingController();

  final _prevLabsCtrl = TextEditingController();
  final _refusalNoteCtrl = TextEditingController();
  final _customLabCtrl = TextEditingController();
  final _customRedSignCtrl = TextEditingController();
  final _coMgmtCtrl = TextEditingController();
  final _specialOrderFreeCtrl = TextEditingController();
  final _medSearchCtrl = TextEditingController();
  final _medSearchFocus = FocusNode();
  final _reassessmentCtrl = TextEditingController();
  final _o2Ctrl = TextEditingController();
  late TextEditingController _informedDrCtrl;
  late TextEditingController _informedTimeCtrl;

  final _cpapPeepCtrl = TextEditingController(text: '5');
  final _cpapFio2Ctrl = TextEditingController(text: '40');
  final _bipapIpapCtrl = TextEditingController(text: '12');
  final _bipapEpapCtrl = TextEditingController(text: '5');
  final _bipapFio2Ctrl = TextEditingController(text: '50');
  final _bipapRateCtrl = TextEditingController(text: '');

  String _ventMode = 'AC/VC';
  double _ventMlPerKg = 7.0;
  final _ventTvPinspCtrl = TextEditingController(text: '420 mL');
  final _ventRrCtrl = TextEditingController(text: '14');
  final _ventPeepCtrl = TextEditingController(text: '5');
  final _ventFio2Ctrl = TextEditingController(text: '50');

  bool _forIntubation = false;
  final Set<String> _selectedRefusalTypes = {};
  bool _isComatoseOrMinor = false;
  List<CustomMedication> _medBank = [];
  String? _currentSavedPatientId;

  final Map<String, _LabUnit> _labUnitOverrides = {};
  _LabUnit? _draggingLabUnit;
  _LabUnit _newLabTargetUnit = _LabUnit.laboratory;

  static const _dispositionOptions = ['Admit', 'Transfer', 'Discharge', 'HAMA'];
  static const _refusalOptions = ['HAMA', 'DNR', 'DNI', 'Treatment Refusal'];
  static const _individualRedSigns = [
    'Stridor',
    'Respiratory distress',
    'Central cyanosis',
    'Capillary refill > 3 sec',
    'Weak and fast pulse',
    'Heavy bleeding',
    'Unresponsive',
    'Active convulsions',
    'Hypoglycaemia',
    'Chest pain (>50y)',
    'Abdominal pain (>50y)',
    'ECG acute ischaemia',
    'On anticoagulation',
    'Bleeding disorder',
    'High-risk trauma',
  ];
  static const _quickO2Checkboxes = [
    'Room Air (O2 ONLY if SpO2 < 94%)',
    'O2 via Nasal Cannula 2-4 LPM',
    'O2 via Face Mask 6-10 LPM',
    'O2 via NRBM 10-15 LPM',
    'CPAP',
    'BiPAP',
    'Mechanical Ventilator',
    'Intubation',
  ];
  static const _quickMonitoringCheckboxes = [
    'Hook to Cardiac Monitor',
    'Vitals Q15 min',
    'Vitals Q30 min',
    'Vitals Q1 hr',
    'Vitals Q4 hrs',
    'Strict Hourly I&O',
    'I&O Qshift',
  ];

  double? get _weightKg => double.tryParse(_weightCtrl.text.trim());
  double? get _heightCm => double.tryParse(_heightCtrl.text.trim());
  double? get _egfrMlMin => double.tryParse(_egfrCtrl.text.trim());

  bool get _isFemaleFromAgeSex =>
      RegExp(r'(?:^|[\s/,])f(?:emale)?(?:$|[\s/,])')
          .hasMatch(_ageSexCtrl.text.trim().toLowerCase());

  bool _detectMinorOrComatose() {
    final ageMatch = RegExp(r'^(\d+)').firstMatch(_ageSexCtrl.text.trim());
    if (ageMatch != null) {
      final age = int.tryParse(ageMatch.group(1)!) ?? 18;
      final lowerAge = _ageSexCtrl.text.toLowerCase();
      if (lowerAge.contains('mo') ||
          lowerAge.contains('day') ||
          lowerAge.contains('wk') ||
          age < 18) {
        return true;
      }
    }
    final neuro =
        (widget.orderSet?.primarySurvey['disability'] ?? '').toLowerCase();
    return neuro.contains('comatose') ||
        neuro.contains('unresponsive') ||
        neuro.contains('gcs 3');
  }

  String _formatHeadToToeSummary(Map<String, dynamic> secondary) {
    const labels = {
      'general': 'General',
      'neuro': 'Neuro/Psych',
      'heent': 'HEENT',
      'neck_cspine': 'Neck/C-spine',
      'respiratory': 'Respiratory',
      'cardiac': 'Cardiac',
      'abdomen': 'Abdomen',
      'pelvis': 'Pelvis',
      'gu_rectal': 'GU/Rectal',
      'msk': 'MSK',
      'skin': 'Skin',
    };

    final normalKeys = (secondary['head_to_toe_normal_systems'] ?? '')
        .toString()
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final normalText =
        normalKeys.map((k) => '${labels[k] ?? k} (N)').join(', ');
    final abnormalText =
        (secondary['head_to_toe_abnormal'] ?? '').toString().trim();

    final parts = <String>[
      if (normalText.isNotEmpty) 'Normal: $normalText',
      if (abnormalText.isNotEmpty) 'Abnormal/Positive (L/R): $abnormalText',
    ];
    return parts.join(' | ');
  }

  String _buildRefusalStatement() {
    if (_selectedRefusalTypes.isEmpty) return '';
    final subject =
        _isComatoseOrMinor ? "Patient's family/relatives" : 'Patient';
    final tags = _selectedRefusalTypes.join(' / ');
    return '[$tags] $subject declined treatment after risks and benefits were explained. Verbalized understanding and maintained refusal. Watcher notified, education reinforced and questions addressed.';
  }

  void _refreshRefusalNoteAndSync() {
    final generated = _buildRefusalStatement();
    _refusalNoteCtrl.text = generated;
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    updated.secondarySurvey['refusal_types'] = _selectedRefusalTypes.join(',');
    updated.secondarySurvey['refusal_note'] = generated;
    widget.onOrderUpdated(updated);
  }

  double? _computeIdealBodyWeightKg({double? heightCm, bool? isFemale}) {
    final h = heightCm ?? _heightCm;
    if (h == null || h <= 0) return null;
    final base = (isFemale ?? _isFemaleFromAgeSex) ? 45.5 : 50.0;
    final ibw = base + 0.91 * (h - 152.4);
    return ibw > 0 ? ibw : null;
  }

  int _computeTargetVtMl(
      {double? heightCm, bool? isFemale, double mlPerKg = 7.0}) {
    final ibw =
        _computeIdealBodyWeightKg(heightCm: heightCm, isFemale: isFemale);
    return ((ibw ?? _weightKg ?? 60.0) * mlPerKg).round();
  }

  void _recalculateVentVtFromHeight() {
    if (_ventMode == 'AC/PC' || _ventMode == 'PSV') return;
    _ventTvPinspCtrl.text = '${_computeTargetVtMl(mlPerKg: _ventMlPerKg)} mL';
    final currentO2 = widget.orderSet?.nursing['o2_support'] ?? '';
    if (currentO2.toLowerCase().startsWith('mechanical ventilator')) {
      _syncRespiratorySettings('Mechanical Ventilator');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dateTimeCtrl = TextEditingController(
        text: DateFormat('MM/dd/yyyy HH:mm').format(DateTime.now()));
    _informedDrCtrl =
        TextEditingController(text: widget.orderSet?.attendingInformedName ?? '');
    _informedTimeCtrl = TextEditingController(
        text: (widget.orderSet?.attendingInformedTime ?? '').isEmpty
            ? DateFormat('HH:mm').format(DateTime.now())
            : widget.orderSet!.attendingInformedTime);
    _reassessmentCtrl.text = widget.orderSet?.reassessmentNote ?? '';
    _coMgmtCtrl.text = widget.orderSet?.coManagement ?? '';
    _o2Ctrl.text = widget.orderSet?.nursing['o2_support'] ?? '';
    _loadPhysicianProfile();
    _loadMedBank();
    _syncFromSavedPatientIfAny();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final c in [
      _facilityCtrl,
      _nameCtrl,
      _ageSexCtrl,
      _roomCtrl,
      _dispositionCtrl,
      _weightCtrl,
      _heightCtrl,
      _egfrCtrl,
      _dateTimeCtrl,
      _doctorNameCtrl,
      _licenseCtrl,
      _admittingDrCtrl,
      _prevLabsCtrl,
      _refusalNoteCtrl,
      _customLabCtrl,
      _customRedSignCtrl,
      _coMgmtCtrl,
      _specialOrderFreeCtrl,
      _medSearchCtrl,
      _reassessmentCtrl,
      _o2Ctrl,
      _informedDrCtrl,
      _informedTimeCtrl,
      _cpapPeepCtrl,
      _cpapFio2Ctrl,
      _bipapIpapCtrl,
      _bipapEpapCtrl,
      _bipapFio2Ctrl,
      _bipapRateCtrl,
      _ventTvPinspCtrl,
      _ventRrCtrl,
      _ventPeepCtrl,
      _ventFio2Ctrl,
    ]) {
      c.dispose();
    }
    _medSearchFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadMedBank();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadMedBank();
  }

  @override
  void didUpdateWidget(covariant ActivePatientScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadMedBank();
    if (widget.savedPatientOrder != oldWidget.savedPatientOrder ||
        widget.orderSet?.id != oldWidget.orderSet?.id ||
        widget.orderSet?.nursing['o2_support'] !=
            oldWidget.orderSet?.nursing['o2_support']) {
      _syncFromSavedPatientIfAny();
    }
  }

  String _cleanNumber(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toString();

  String _getMedMetaTag(CustomMedication med, String prefix) {
    for (final segment in med.notes.split('|')) {
      final s = segment.trim();
      if (s.toLowerCase().startsWith(prefix.toLowerCase())) {
        return s.substring(prefix.length).trim();
      }
    }
    return '';
  }

  String _extractFreeClinicalNotes(CustomMedication med) {
    final parts = <String>[];
    for (final seg in med.notes.split('|')) {
      final s = seg.trim();
      if (s.isEmpty) continue;
      final lower = s.toLowerCase();
      if (lower.startsWith('strength:') ||
          lower.startsWith('route_detail:') ||
          lower.startsWith('duration:') ||
          lower.startsWith('prn_reason:') ||
          lower.startsWith('pdf_override:') ||
          lower.startsWith('hold:') ||
          lower.startsWith('bag_')) {
        continue;
      }
      parts.add(s);
    }
    return parts.join('; ');
  }

  String _normalizeRoute(String rawRoute) {
    final r = rawRoute.trim();
    switch (r.toLowerCase()) {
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
        return r;
    }
  }

  String _extractInfusionDuration(CustomMedication med) {
    final val = _getMedMetaTag(med, 'duration:');
    return val.isNotEmpty ? val : 'Continuous';
  }

  String _baseMassUnit(String u) {
    final l = u.toLowerCase();
    if (l.startsWith('units')) return 'units';
    if (l.startsWith('mcg')) return 'mcg';
    if (l.startsWith('g/')) return 'g';
    return 'mg';
  }

  String _formatMedDisplayTitle(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    return b.isEmpty ? g : '$g ($b)';
  }

  String _formatMedSubtitle(CustomMedication med) {
    final cleanVal = _cleanNumber(med.doseValue);
    final isFlat = med.doseUnit == 'mg/dose' ||
        med.doseUnit == 'g/dose' ||
        med.doseUnit == 'units/dose';
    final doseText = isFlat
        ? '$cleanVal ${med.doseUnit.replaceAll('/dose', '')}'
        : '$cleanVal ${med.doseUnit}';
    final dur = med.route.toLowerCase().contains('infusion')
        ? ' • ${_extractInfusionDuration(med)}'
        : '';
    final freq =
        med.frequency.trim().isEmpty ? '' : ' • ${med.frequency.trim()}';
    return '$doseText • ${med.route}$dur$freq';
  }

  double _computeCcPerHr({
    required double rate,
    required String rateUnit,
    required double bagAmt,
    required double bagMl,
  }) {
    if (bagAmt <= 0 || bagMl <= 0 || rate <= 0) return 0.0;
    final amtHr = rateUnit.toLowerCase().endsWith('/min') ? rate * 60.0 : rate;
    final bagUnitAmt =
        (rateUnit.toLowerCase().startsWith('mcg') && bagAmt <= 500)
            ? bagAmt * 1000.0
            : bagAmt;
    return (amtHr / bagUnitAmt) * bagMl;
  }

  String _formatStrengthAndCount(
    CustomMedication med,
    double doseVal,
    String baseUnit,
  ) {
    final tagStrength = _getMedMetaTag(med, 'strength:');
    final routeLower = med.route.trim().toLowerCase();
    final isTabletOrCap = routeLower.contains('tablet') ||
        routeLower.contains('capsule') ||
        tagStrength.toLowerCase().contains('tab') ||
        tagStrength.toLowerCase().contains('cap');

    double? unitStrength = double.tryParse(
      RegExp(r'(\d+(?:\.\d+)?)').firstMatch(tagStrength)?.group(1) ?? '',
    );
    if ((unitStrength == null || unitStrength <= 0) && med.stockMg > 0) {
      unitStrength = med.stockMg;
    }

    final formNoun = routeLower.contains('capsule') ||
            tagStrength.toLowerCase().contains('cap')
        ? 'capsule'
        : 'tablet';

    if (isTabletOrCap &&
        unitStrength != null &&
        unitStrength > 0 &&
        (baseUnit == 'mg' || baseUnit == 'mcg' || baseUnit == 'g')) {
      final count = doseVal / unitStrength;
      final isWholeish = (count - count.round()).abs() < 0.05;
      if (isWholeish && count > 0) {
        final n = count.round();
        final unitLabel = n == 1 ? formNoun : '${formNoun}s';
        final strengthLabel = tagStrength.isNotEmpty
            ? tagStrength
            : '${_cleanNumber(unitStrength)} $baseUnit/$formNoun';
        return '$n $unitLabel ($strengthLabel)';
      }
    }
    return tagStrength.isNotEmpty ? '($tagStrength)' : '';
  }

  String _formatStandardMedLine(
    CustomMedication med,
    String name,
    String doseSegment, {
    double? computedDoseValue,
    String? computedBaseUnit,
    bool isPrn = false,
  }) {
    final cleanVal = computedDoseValue ?? med.doseValue;
    final baseUnit = computedBaseUnit ?? _baseMassUnit(med.doseUnit);
    final unitCountPart = _formatStrengthAndCount(med, cleanVal, baseUnit);

    final routeOverride = _getMedMetaTag(med, 'route_detail:');
    final route =
        routeOverride.isNotEmpty ? routeOverride : _normalizeRoute(med.route);

    final freq = med.frequency.trim();
    final rawInd = _getMedMetaTag(med, 'prn_reason:');
    final hasPrnInFreq = freq.toUpperCase().contains('PRN');

    String freqPart = freq;
    if (rawInd.isNotEmpty) {
      if (hasPrnInFreq) {
        freqPart = '$freq $rawInd';
      } else if (rawInd.toUpperCase().startsWith('PRN')) {
        freqPart = freqPart.isEmpty ? rawInd : '$freqPart $rawInd';
      } else {
        final isExplicitPrn = isPrn ||
            med.notes.toLowerCase().contains('prn:true') ||
            freqPart.isEmpty;
        final indTag = isExplicitPrn ? 'PRN $rawInd' : '($rawInd)';
        freqPart = freqPart.isEmpty ? indTag : '$freqPart $indTag';
      }
    }

    final dur = _getMedMetaTag(med, 'duration:');
    final durPart =
        (dur.isNotEmpty && dur.toLowerCase() != 'continuous') ? ', $dur' : '';

    final holdNote = _getMedMetaTag(med, 'hold:');
    final freeNotes = _extractFreeClinicalNotes(med);
    final tailParts = <String>[
      if (freeNotes.isNotEmpty) freeNotes,
      if (holdNote.isNotEmpty) 'hold $holdNote',
    ];
    final tailPart = tailParts.isEmpty ? '' : ' (${tailParts.join('; ')})';

    final doseWithCount =
        unitCountPart.isEmpty ? doseSegment : '$doseSegment, $unitCountPart';

    return '$name: $doseWithCount $route${freqPart.isEmpty ? "" : " $freqPart"}$durPart$tailPart'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  List<String> _buildFormattedMedOrderLines(CustomMedication med,
      {double? overrideWeight}) {
    final pdfOverride = _getMedMetaTag(med, 'pdf_override:');
    if (pdfOverride.isNotEmpty) return [pdfOverride];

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
      final rawBolus = unitLower.contains('/kg')
          ? ((wt != null && wt > 0) ? med.doseValue * wt : 0.0)
          : med.doseValue;
      final cap = med.maxDailyMg;
      final exceeded = cap > 0 && rawBolus > cap;
      final finalBolus = exceeded ? cap : rawBolus;
      final bolusStr =
          _cleanNumber(double.parse(finalBolus.toStringAsFixed(1)));
      final capNote =
          exceeded ? ' [capped at Max ${_cleanNumber(cap)} $massUnit]' : '';
      final bolusLine = '$name: $bolusStr $massUnit IV Push bolus$capNote';

      final infRate =
          double.tryParse(_getMedMetaTag(med, 'inf_rate:')) ?? 0.0;
      if (infRate <= 0) return [bolusLine];
      final infUnit = _getMedMetaTag(med, 'inf_unit:');
      final infMax = double.tryParse(_getMedMetaTag(med, 'inf_max:')) ?? 0.0;
      final infMaxUnit = _getMedMetaTag(med, 'inf_max_unit:');
      final infMassUnit = _baseMassUnit(infUnit);
      final isInfPerKg = infUnit.toLowerCase().contains('/kg');

      double rawInf =
          isInfPerKg ? ((wt != null && wt > 0) ? infRate * wt : 0.0) : infRate;
      final infExceeded = infMax > 0 && rawInf > infMax;
      final finalInf = infExceeded ? infMax : rawInf;
      final outUnit = isInfPerKg
          ? infUnit.replaceFirst(RegExp(r'/kg', caseSensitive: false), '')
          : infUnit;

      final bagAmt = double.tryParse(_getMedMetaTag(med, 'bag_amt:')) ?? 0.0;
      final bagMl = double.tryParse(_getMedMetaTag(med, 'bag_ml:')) ?? 0.0;
      final bagDil = _getMedMetaTag(med, 'bag_diluent:');
      final ccPerHr = _computeCcPerHr(
        rate: finalInf,
        rateUnit: outUnit,
        bagAmt: bagAmt,
        bagMl: bagMl,
      );

      final infValStr =
          _cleanNumber(double.parse(finalInf.toStringAsFixed(1)));
      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${_cleanNumber(bagAmt)} $infMassUnit + ${_cleanNumber(bagMl)}cc ${bagDil.isEmpty ? "D5W" : bagDil})'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final maxLabel = infMax > 0
          ? ' [Max ${_cleanNumber(infMax)} ${infMaxUnit.isEmpty ? "$infMassUnit/hr" : infMaxUnit}]'
          : '';
      return [
        bolusLine,
        '$name Drip$bagLabel: Start at $infValStr $outUnit$ccLabel continuous IV infusion$maxLabel for ${_extractInfusionDuration(med)}',
      ];
    }

    if (unitLower.endsWith('/min') || unitLower.endsWith('/hr')) {
      final isPerKg = unitLower.contains('/kg');
      final rawRate = isPerKg
          ? ((wt != null && wt > 0) ? med.doseValue * wt : 0.0)
          : med.doseValue;
      final capVal = med.maxDailyMg;
      final finalRate = (capVal > 0 && rawRate > capVal) ? capVal : rawRate;
      final outUnit = isPerKg
          ? med.doseUnit.replaceFirst(RegExp(r'/kg', caseSensitive: false), '')
          : med.doseUnit;

      final bagAmt = double.tryParse(_getMedMetaTag(med, 'bag_amt:')) ?? 0.0;
      final bagMl = double.tryParse(_getMedMetaTag(med, 'bag_ml:')) ?? 0.0;
      final bagDil = _getMedMetaTag(med, 'bag_diluent:');
      final ccPerHr = _computeCcPerHr(
        rate: finalRate,
        rateUnit: outUnit,
        bagAmt: bagAmt,
        bagMl: bagMl,
      );

      final valStr = _cleanNumber(double.parse(finalRate.toStringAsFixed(2)));
      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${_cleanNumber(bagAmt)} ${massUnit == "units" ? "units" : "mg"} + ${_cleanNumber(bagMl)}cc ${bagDil.isEmpty ? "D5W" : bagDil})'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final maxTag = _getMedMetaTag(med, 'maxunit:');
      final maxLabel = capVal > 0
          ? ' [Max ${_cleanNumber(capVal)} ${maxTag.isEmpty ? outUnit : maxTag}]'
          : '';
      return [
        '$name$bagLabel: Start at $valStr $outUnit$ccLabel IV infusion$maxLabel — ${_extractInfusionDuration(med)}'
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim()
      ];
    }

    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'mcg/dose' ||
        unitLower == 'units/dose';
    String doseSegment;
    double computedDoseVal = med.doseValue;
    if (isFlat) {
      doseSegment = '$cleanVal ${unitLower == 'g/dose' ? 'g' : massUnit}';
    } else if (wt != null &&
        wt > 0 &&
        (unitLower == 'mg/kg/dose' ||
            unitLower == 'units/kg' ||
            unitLower == 'mcg/kg')) {
      double totalVal = med.doseValue * wt;
      if (med.maxDailyMg > 0 && totalVal > med.maxDailyMg) {
        totalVal = med.maxDailyMg;
      }
      computedDoseVal = double.parse(totalVal.toStringAsFixed(1));
      final volStr = med.stockMg > 0
          ? ' (${((totalVal / med.stockMg) * med.stockMl).toStringAsFixed(1)} mL)'
          : '';
      doseSegment =
          '${_cleanNumber(computedDoseVal)} $massUnit$volStr ($cleanVal ${med.doseUnit})';
    } else if (wt != null && wt > 0 && unitLower == 'mg/kg/day') {
      final div = med.dividesPerDay > 0 ? med.dividesPerDay : 1;
      final perDoseMg = (med.doseValue * wt) / div;
      computedDoseVal = double.parse(perDoseMg.toStringAsFixed(1));
      final volStr = med.stockMg > 0
          ? ' (${((perDoseMg / med.stockMg) * med.stockMl).toStringAsFixed(1)} mL)'
          : '';
      doseSegment =
          '${_cleanNumber(computedDoseVal)} mg$volStr ($cleanVal mg/kg/day)';
    } else {
      doseSegment = '$cleanVal ${med.doseUnit}';
    }

    if (isInfusion) {
      return [
        '$name: $doseSegment IV as an infusion to run for ${_extractInfusionDuration(med)}$freqPart'
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim()
      ];
    }
    return [
      _formatStandardMedLine(
        med,
        name,
        doseSegment,
        computedDoseValue: computedDoseVal,
        computedBaseUnit: massUnit,
      )
    ];
  }

  Future<void> _editOrderLineDialog({
    required String title,
    required String initialValue,
    required ValueChanged<String> onSave,
  }) async {
    final ctrl = TextEditingController(text: initialValue);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 540,
          child: TextField(
            controller: ctrl,
            maxLines: 3,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: "Doctor's Order / SIG Line",
              isDense: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ClinicalColors.normalGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Line'),
          ),
        ],
      ),
    );

    final nextText = ctrl.text.trim();
    ctrl.dispose();
    if (saved == true && mounted && nextText.isNotEmpty) {
      onSave(nextText);
    }
  }

  String _labKey(String lab) => lab.trim().toUpperCase();

  String _encodeLabUnitOverrides() {
    if (_labUnitOverrides.isEmpty) return '';
    return _labUnitOverrides.entries
        .map((e) => '${e.key}=${e.value.name}')
        .join('|');
  }

  void _decodeLabUnitOverrides(String raw) {
    _labUnitOverrides.clear();
    if (raw.trim().isEmpty) return;
    for (final part in raw.split('|')) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim().toUpperCase();
      final unitName = part.substring(idx + 1).trim().toLowerCase();
      for (final u in _LabUnit.values) {
        if (u.name == unitName) {
          _labUnitOverrides[key] = u;
          break;
        }
      }
    }
  }

  String _labUnitShortLabel(_LabUnit u) {
    switch (u) {
      case _LabUnit.poct:
        return 'POCT';
      case _LabUnit.laboratory:
        return 'Laboratory';
      case _LabUnit.radiology:
        return 'Radiology';
      case _LabUnit.respiratory:
        return 'Respiratory';
    }
  }

  void _assignLabToUnit(String lab, _LabUnit targetUnit, DoctorOrderSet o) {
    final updated = o.copyWith();
    if (!updated.labsSelected.contains(lab)) {
      updated.labsSelected.add(lab);
    }
    _labUnitOverrides[_labKey(lab)] = targetUnit;
    updated.secondarySurvey['lab_unit_overrides'] = _encodeLabUnitOverrides();
    setState(() => _draggingLabUnit = null);
    widget.onOrderUpdated(updated);
  }

  _LabUnit _classifyLabUnit(String item) {
    final override = _labUnitOverrides[_labKey(item)];
    if (override != null) return override;

    final s = item.trim().toUpperCase();
    if (s.contains('ECG') ||
        s.contains('POCUS') ||
        s.contains('PREGNANCY') ||
        s.contains('POCT')) {
      return _LabUnit.poct;
    }
    if (s.contains('ABG') || s.contains('VBG') || s.contains('BLOOD GAS')) {
      return _LabUnit.respiratory;
    }
    if (s.contains('CHEST') ||
        s.contains('X-RAY') ||
        s.contains('XRAY') ||
        s.contains('CT') ||
        s.contains('MRI') ||
        s.contains('UTZ') ||
        s.contains('ULTRASOUND') ||
        s.contains('PELVIS') ||
        s.contains('CRANIUM') ||
        s.contains('DOPPLER') ||
        s.contains('ECHO') ||
        s.contains('ANGIO')) {
      return _LabUnit.radiology;
    }
    return _LabUnit.laboratory;
  }

  Future<void> _loadMedBank() async {
    final bank = await LocalDbService.getMedications();
    if (!mounted) return;
    final seen = <String>{};
    final dedup = <CustomMedication>[];
    for (final m in bank) {
      final key =
          '${m.genericName.trim().toLowerCase()}|${m.brandName.trim().toLowerCase()}|${m.doseValue}|${m.doseUnit.trim().toLowerCase()}|${m.route.trim().toLowerCase()}|${m.frequency.trim().toLowerCase()}';
      if (seen.add(key)) dedup.add(m);
    }
    setState(() => _medBank = dedup);
  }

  bool _isRsiLine(String line) {
    final u = line.trim().toUpperCase();
    return u.startsWith('RSI:') ||
        u.startsWith('RSI PRE-TREATMENT:') ||
        u.startsWith('RSI INDUCTION:') ||
        u.startsWith('RSI PARALYTIC:');
  }

  bool _isPostIntubationLine(String line) {
    final u = line.trim().toUpperCase();
    return u.startsWith('POST-INTUB:') ||
        u.startsWith('POST-INTUBATION') ||
        u.startsWith('PRE-INTUBATION:') ||
        u.startsWith('ETT PLACEMENT:') ||
        u.startsWith('VENT & AIRWAY CARE:') ||
        u.startsWith('STRESS ULCER PROPHYLAXIS:');
  }

  String _stripOrderTag(String line) => line
      .replaceFirst(RegExp(r'^RSI:\s*', caseSensitive: false), '')
      .replaceFirst(RegExp(r'^POST-INTUB:\s*', caseSensitive: false), '')
      .trim();

  void _syncFromSavedPatientIfAny() {
    final s = widget.savedPatientOrder;
    final o = widget.orderSet;
    if (s != null) {
      _currentSavedPatientId = s.id;
      _facilityCtrl.text = s.facilityTitle;
      _nameCtrl.text = s.patientName;
      _ageSexCtrl.text = s.ageSex;
      _roomCtrl.text = s.room;
      _weightCtrl.text = s.weightKg?.toString() ?? '';
      _dateTimeCtrl.text = s.dateTimeStr;
      _doctorNameCtrl.text = s.doctorName;
      _licenseCtrl.text = s.licenseNo;
      _admittingDrCtrl.text = s.attendingEmPhysician;
    } else {
      _currentSavedPatientId = null;
      _dateTimeCtrl.text = DateFormat('MM/dd/yyyy HH:mm').format(DateTime.now());
      final r = (o?.admission['room'] ?? '').trim();
      if (r.isNotEmpty) _roomCtrl.text = r;
      final svc = (o?.admission['service'] ?? '').trim();
      if (svc.isNotEmpty && !svc.contains('______')) _admittingDrCtrl.text = svc;
    }

    _decodeLabUnitOverrides(
        (o?.secondarySurvey['lab_unit_overrides'] ?? '').toString());

    final h = (o?.admission['height_cm'] ?? '').trim();
    if (h.isNotEmpty) _heightCtrl.text = h;

    final disp = (o?.admission['disposition'] ?? '').trim();
    _dispositionCtrl.text = _dispositionOptions.contains(disp)
        ? disp
        : (disp.isNotEmpty && !disp.contains('/') ? disp : 'Admit');

    _prevLabsCtrl.text = (o?.secondarySurvey['previous_labs'] ?? '').trim();
    _selectedRefusalTypes
      ..clear()
      ..addAll((o?.secondarySurvey['refusal_types'] ?? '')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty));
    if (_dispositionCtrl.text.trim().toUpperCase() == 'HAMA' &&
        !_selectedRefusalTypes.contains('HAMA')) {
      _selectedRefusalTypes.add('HAMA');
    }

    final savedRefusal = (o?.secondarySurvey['refusal_note'] ?? '').trim();
    _isComatoseOrMinor =
        savedRefusal.contains('family/relatives') || _detectMinorOrComatose();
    _refusalNoteCtrl.text = savedRefusal.isNotEmpty
        ? savedRefusal
        : (_selectedRefusalTypes.isNotEmpty ? _buildRefusalStatement() : '');

    _forIntubation = (o?.statMedications ?? []).any(_isRsiLine) ||
        (o?.maintenanceMedications ?? []).any(_isPostIntubationLine) ||
        (o?.specialOrders ?? []).any(_isPostIntubationLine);

    _informedDrCtrl.text = o?.attendingInformedName ?? '';
    _informedTimeCtrl.text = (o?.attendingInformedTime ?? '').isEmpty
        ? DateFormat('HH:mm').format(DateTime.now())
        : o!.attendingInformedTime;
    _reassessmentCtrl.text = o?.reassessmentNote ?? '';
    _coMgmtCtrl.text = o?.coManagement ?? '';

    final o2Text = o?.nursing['o2_support'] ?? '';
    if (_o2Ctrl.text != o2Text) {
      _o2Ctrl.text = o2Text;
    }
  }

  void _syncHeaderAdmissionFields() {
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    final disp = _dispositionCtrl.text.trim();
    updated.admission['room'] = _roomCtrl.text.trim();
    updated.admission['disposition'] = disp;
    if (_heightCtrl.text.trim().isNotEmpty) {
      updated.admission['height_cm'] = _heightCtrl.text.trim();
    }
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      updated.admission['service'] = _admittingDrCtrl.text.trim();
    }
    if (disp.toUpperCase() == 'HAMA' &&
        !_selectedRefusalTypes.contains('HAMA')) {
      _selectedRefusalTypes.add('HAMA');
      _isComatoseOrMinor = _isComatoseOrMinor || _detectMinorOrComatose();
      final gen = _buildRefusalStatement();
      _refusalNoteCtrl.text = gen;
      updated.secondarySurvey['refusal_types'] =
          _selectedRefusalTypes.join(',');
      updated.secondarySurvey['refusal_note'] = gen;
    }
    widget.onOrderUpdated(updated);
  }

  Future<void> _loadPhysicianProfile() async {
    final prof = await LocalDbService.getPhysicianProfile();
    if (!mounted || widget.savedPatientOrder != null) return;
    setState(() {
      _doctorNameCtrl.text =
          prof['doctor_name'] ?? 'FREOMEL RYAN E. JANUTO, MD';
      _licenseCtrl.text = prof['license_no'] ?? '145966';
      if (_admittingDrCtrl.text.trim().isEmpty) {
        _admittingDrCtrl.text = prof['attending_em'] ?? '';
      }
    });
  }

  Future<void> _savePhysicianProfile() async {
    await LocalDbService.savePhysicianProfile(
      doctorName: _doctorNameCtrl.text.trim(),
      licenseNo: _licenseCtrl.text.trim(),
      attendingEm: _admittingDrCtrl.text.trim(),
    );
  }

  Future<void> _pickCustomDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035));
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(now));
    if (time == null || !mounted) return;
    setState(() {
      _dateTimeCtrl.text = DateFormat('MM/dd/yyyy HH:mm').format(
          DateTime(date.year, date.month, date.day, time.hour, time.minute));
    });
  }

  DoctorOrderSet _buildSyncedOrderSet() {
    final synced = widget.orderSet!.copyWith(
      coManagement: _coMgmtCtrl.text.trim(),
      attendingInformedName: _informedDrCtrl.text.trim(),
      attendingInformedTime: _informedTimeCtrl.text.trim(),
      reassessmentNote: _reassessmentCtrl.text.trim(),
    );
    synced.admission['room'] = _roomCtrl.text.trim();
    synced.admission['disposition'] = _dispositionCtrl.text.trim();
    synced.nursing['o2_support'] = _o2Ctrl.text.trim();
    synced.secondarySurvey['previous_labs'] = _prevLabsCtrl.text.trim();
    synced.secondarySurvey['refusal_types'] = _selectedRefusalTypes.join(',');
    synced.secondarySurvey['refusal_note'] = _refusalNoteCtrl.text.trim();
    synced.secondarySurvey['lab_unit_overrides'] = _encodeLabUnitOverrides();
    if (_heightCtrl.text.trim().isNotEmpty) {
      synced.admission['height_cm'] = _heightCtrl.text.trim();
    }
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      synced.admission['service'] = _admittingDrCtrl.text.trim();
    }
    return synced;
  }

  Future<void> _saveChartPerPatientName() async {
    if (widget.orderSet == null) return;
    await _savePhysicianProfile();
    final pName = _nameCtrl.text.trim();
    if (pName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Please enter Patient Name before saving the chart.'),
        backgroundColor: ClinicalColors.emergencyRed,
      ));
      return;
    }
    _currentSavedPatientId ??= const Uuid().v4();
    await LocalDbService.savePatientOrder(SavedPatientOrder(
      id: _currentSavedPatientId!,
      facilityTitle: _facilityCtrl.text.trim(),
      patientName: pName,
      ageSex: _ageSexCtrl.text.trim(),
      room: _roomCtrl.text.trim(),
      weightKg: _weightKg,
      dateTimeStr: _dateTimeCtrl.text.trim(),
      doctorName: _doctorNameCtrl.text.trim(),
      licenseNo: _licenseCtrl.text.trim(),
      attendingEmPhysician: _admittingDrCtrl.text.trim(),
      orderSet: _buildSyncedOrderSet(),
      savedAtIso: DateTime.now().toUtc().toIso8601String(),
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Saved Doctors Order for $pName'),
      backgroundColor: ClinicalColors.normalGreen,
    ));
  }

  void _toggleRedSign(String sign, bool checked) {
    if (widget.orderSet == null) return;
    final list = List<String>.from(widget.orderSet!.highRiskRedSigns);
    checked
        ? (!list.contains(sign) ? list.add(sign) : null)
        : list.remove(sign);
    widget.onOrderUpdated(widget.orderSet!.copyWith(highRiskRedSigns: list));
  }

  void _addEncodedRedSign() {
    if (widget.orderSet == null) return;
    final custom = _customRedSignCtrl.text.trim();
    if (custom.isEmpty) return;
    final list = List<String>.from(widget.orderSet!.highRiskRedSigns);
    if (!list.contains(custom)) list.add(custom);
    _customRedSignCtrl.clear();
    widget.onOrderUpdated(widget.orderSet!.copyWith(highRiskRedSigns: list));
  }

  void _toggleMonitoringCheckbox(String item, bool checked) {
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    final parts = (updated.nursing['vitals'] ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (checked) {
      if (!parts.any((p) => p.toLowerCase() == item.toLowerCase())) {
        parts.add(item);
      }
    } else {
      parts.removeWhere((p) => p.toLowerCase() == item.toLowerCase());
    }
    updated.nursing['vitals'] = parts.join(', ');
    widget.onOrderUpdated(updated);
  }

  String _composeCpapOrder() =>
      'CPAP (PEEP ${_cpapPeepCtrl.text.trim().isEmpty ? "5" : _cpapPeepCtrl.text.trim()} cmH2O, FiO2 ${_cpapFio2Ctrl.text.trim().isEmpty ? "40" : _cpapFio2Ctrl.text.trim()}%)';

  String _composeBipapOrder() {
    final rate = _bipapRateCtrl.text.trim();
    return 'BiPAP (IPAP ${_bipapIpapCtrl.text.trim().isEmpty ? "12" : _bipapIpapCtrl.text.trim()} / EPAP ${_bipapEpapCtrl.text.trim().isEmpty ? "5" : _bipapEpapCtrl.text.trim()} cmH2O, FiO2 ${_bipapFio2Ctrl.text.trim().isEmpty ? "50" : _bipapFio2Ctrl.text.trim()}%${rate.isEmpty ? "" : ", Backup RR $rate bpm"})';
  }

  String _composeMechVentOrder() {
    final ibw = _computeIdealBodyWeightKg();
    final ibwTag = ibw != null
        ? ' [IBW ${ibw.toStringAsFixed(1)} kg @ ${_cleanNumber(_ventMlPerKg)} mL/kg]'
        : '';
    final tvOrP = _ventTvPinspCtrl.text.trim().isEmpty
        ? '${_computeTargetVtMl(mlPerKg: _ventMlPerKg)} mL'
        : _ventTvPinspCtrl.text.trim();
    return 'Mechanical Ventilator ($_ventMode, TV/Pinsp $tvOrP$ibwTag, RR ${_ventRrCtrl.text.trim().isEmpty ? "14" : _ventRrCtrl.text.trim()} bpm, PEEP ${_ventPeepCtrl.text.trim().isEmpty ? "5" : _ventPeepCtrl.text.trim()} cmH2O, FiO2 ${_ventFio2Ctrl.text.trim().isEmpty ? "50" : _ventFio2Ctrl.text.trim()}%)';
  }

  void _selectO2Checkbox(String item) {
    if (widget.orderSet == null) return;
    if (item == 'Intubation') {
      _openIntubationProtocolDialog();
      return;
    }
    final updated = widget.orderSet!.copyWith();
    _forIntubation = false;
    final String composed;
    if (item == 'CPAP') {
      composed = _composeCpapOrder();
    } else if (item == 'BiPAP') {
      composed = _composeBipapOrder();
    } else if (item == 'Mechanical Ventilator') {
      _recalculateVentVtFromHeight();
      composed = _composeMechVentOrder();
    } else {
      composed = item;
    }
    updated.nursing['o2_support'] = composed;
    _o2Ctrl.text = composed;
    widget.onOrderUpdated(updated);
  }

  void _syncRespiratorySettings(String modeType) {
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    String composed = updated.nursing['o2_support'] ?? '';
    if (modeType == 'CPAP') composed = _composeCpapOrder();
    if (modeType == 'BiPAP') composed = _composeBipapOrder();
    if (modeType == 'Mechanical Ventilator') composed = _composeMechVentOrder();
    updated.nursing['o2_support'] = composed;
    _o2Ctrl.text = composed;
    widget.onOrderUpdated(updated);
  }

  Future<void> _openIntubationProtocolDialog() async {
    if (widget.orderSet == null) return;
    await _loadMedBank();
    if (!mounted) return;

    final modalHeightCtrl =
        TextEditingController(text: _heightCtrl.text.trim());
    final modalWeightCtrl = TextEditingController(
        text: _weightCtrl.text.trim().isEmpty ? '60' : _weightCtrl.text.trim());
    bool modalIsFemale = _isFemaleFromAgeSex;
    double modalMlPerKg = _ventMlPerKg;

    double? calcModalIbw() {
      final h = double.tryParse(modalHeightCtrl.text.trim());
      if (h == null || h <= 0) return null;
      final ibw = (modalIsFemale ? 45.5 : 50.0) + 0.91 * (h - 152.4);
      return ibw > 0 ? ibw : null;
    }

    int calcModalVt() =>
        ((calcModalIbw() ?? double.tryParse(modalWeightCtrl.text.trim()) ?? 60.0) *
                modalMlPerKg)
            .round();

    final intubVtCtrl = TextEditingController(text: calcModalVt().toString());
    String intubVentMode = 'AC/VC';
    final intubRrCtrl = TextEditingController(text: '14');
    final intubFio2Ctrl = TextEditingController(text: '100');
    final intubPeepCtrl = TextEditingController(text: '5');
    final ettSizeCtrl = TextEditingController(text: '7.5');
    final ettDepthCtrl = TextEditingController(text: '21');
    String tubeChoice = 'NGT';

    const rsiOptions = [
      _RsiDrugOption('pretreat_fentanyl', 'Pre-Treatment', '+ Fentanyl (3 mcg/kg)', 'Fentanyl', 3.0, 'mcg/kg', 50.0, 'mcg/mL', 'SIVP'),
      _RsiDrugOption('pretreat_lidocaine', 'Pre-Treatment', '+ Lidocaine (1.5 mg/kg)', 'Lidocaine', 1.5, 'mg/kg', 20.0, 'mg/mL', 'IV'),
      _RsiDrugOption('ind_ketamine_std', 'Induction', '+ Ketamine (1.5 mg/kg)', 'Ketamine', 1.5, 'mg/kg', 50.0, 'mg/mL', 'IV'),
      _RsiDrugOption('ind_ketamine_low', 'Induction', '+ Ketamine Low-Dose (0.75 mg/kg)', 'Ketamine', 0.75, 'mg/kg', 50.0, 'mg/mL', 'IV', clinicalNote: 'ICP / high BP dose'),
      _RsiDrugOption('ind_propofol_std', 'Induction', '+ Propofol (1 mg/kg)', 'Propofol', 1.0, 'mg/kg', 10.0, 'mg/mL', 'IV'),
      _RsiDrugOption('ind_propofol_low', 'Induction', '+ Propofol Reduced (0.2 mg/kg)', 'Propofol', 0.2, 'mg/kg', 10.0, 'mg/mL', 'IV', clinicalNote: 'Hemodynamically unstable dose'),
      _RsiDrugOption('ind_etomidate', 'Induction', '+ Etomidate (0.3 mg/kg)', 'Etomidate', 0.3, 'mg/kg', 2.0, 'mg/mL', 'IV'),
      _RsiDrugOption('ind_midazolam', 'Induction', '+ Midazolam (0.05 mg/kg)', 'Midazolam', 0.05, 'mg/kg', 5.0, 'mg/mL', 'IV'),
      _RsiDrugOption('ind_diazepam', 'Induction', '+ Diazepam (0.2 mg/kg)', 'Diazepam', 0.2, 'mg/kg', 5.0, 'mg/mL', 'IV', maxDoseCap: 20.0),
      _RsiDrugOption('para_rocuronium_std', 'Paralytic', '+ Rocuronium (1 mg/kg)', 'Rocuronium', 1.0, 'mg/kg', 10.0, 'mg/mL', 'IV'),
      _RsiDrugOption('para_rocuronium_shock', 'Paralytic', '+ Rocuronium Shock (1.6 mg/kg)', 'Rocuronium', 1.6, 'mg/kg', 10.0, 'mg/mL', 'IV', clinicalNote: 'Hypotensive / rapid onset dose'),
      _RsiDrugOption('para_succinylcholine_std', 'Paralytic', '+ Succinylcholine (1.5 mg/kg)', 'Succinylcholine', 1.5, 'mg/kg', 100.0, 'mg/mL', 'IV', clinicalNote: 'Avoid if suspected hyperkalemia / renal failure'),
      _RsiDrugOption('para_succinylcholine_shock', 'Paralytic', '+ Succinylcholine Shock (2 mg/kg)', 'Succinylcholine', 2.0, 'mg/kg', 100.0, 'mg/mL', 'IV', clinicalNote: 'Hypotensive dose; avoid if hyperkalemia / renal failure'),
      _RsiDrugOption('para_vecuronium', 'Paralytic', '+ Vecuronium (0.1 mg/kg)', 'Vecuronium', 0.1, 'mg/kg', 1.0, 'mg/mL', 'IV'),
    ];

    final List<_RsiDrugOption> selectedRsi = [];
    final List<CustomMedication> selectedPostMeds = [];

    String formatRsiLine(_RsiDrugOption opt, double wt) {
      double total = opt.mkDose * wt;
      if (opt.maxDoseCap != null && total > opt.maxDoseCap!) {
        total = opt.maxDoseCap!;
      }
      final unitShort = opt.doseUnit.startsWith('mcg') ? 'mcg' : 'mg';
      final totalStr = _cleanNumber(double.parse(total.toStringAsFixed(1)));
      final vol =
          opt.concPerMl > 0 ? (total / opt.concPerMl).toStringAsFixed(1) : '';
      final volSeg = vol.isNotEmpty
          ? ' [$vol mL of ${_cleanNumber(opt.concPerMl)} ${opt.concUnit}]'
          : '';
      final noteSeg = opt.clinicalNote != null ? ' (${opt.clinicalNote})' : '';
      return 'RSI: [${opt.phase}] ${opt.drugName} $totalStr $unitShort (${_cleanNumber(opt.mkDose)} ${opt.doseUnit}) ${opt.route}$volSeg$noteSeg';
    }

    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final ibw = calcModalIbw();
          final actualWt = double.tryParse(modalWeightCtrl.text.trim()) ?? 60.0;
          void refreshVt() => intubVtCtrl.text = calcModalVt().toString();

          Widget buildRsiRow(String title, String phaseKey) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 11.5)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: rsiOptions
                      .where((o) => o.phase == phaseKey)
                      .map((opt) {
                    final sel = selectedRsi.any((e) => e.id == opt.id);
                    return OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: sel
                            ? ClinicalColors.emergencyRed.withOpacity(0.12)
                            : Colors.white,
                        foregroundColor:
                            sel ? ClinicalColors.emergencyRed : Colors.black87,
                        side: BorderSide(
                            color: sel
                                ? ClinicalColors.emergencyRed
                                : Colors.black87,
                            width: sel ? 1.4 : 1.0),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => setDialogState(() {
                        if (sel) {
                          selectedRsi.removeWhere((e) => e.id == opt.id);
                        } else {
                          if (phaseKey == 'Paralytic') {
                            selectedRsi
                                .removeWhere((e) => e.phase == 'Paralytic');
                          }
                          selectedRsi.add(opt);
                        }
                      }),
                      child: Text(opt.chipLabel,
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w600)),
                    );
                  }).toList(),
                ),
              ],
            );
          }

          return AlertDialog(
            title: const Text(
                'Intubation Orders (Separated RSI & Post-Intubation Care)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: SizedBox(
              width: 660,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: modalWeightCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setDialogState(refreshVt),
                            decoration: const InputDecoration(
                                labelText: 'Weight (kg) — RSI', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: modalHeightCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setDialogState(refreshVt),
                            decoration: const InputDecoration(
                                labelText: 'Height (cm) — IBW Vt',
                                isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                            label: const Text('Male',
                                style: TextStyle(fontSize: 11)),
                            selected: !modalIsFemale,
                            onSelected: (_) => setDialogState(() {
                                  modalIsFemale = false;
                                  refreshVt();
                                })),
                        const SizedBox(width: 4),
                        ChoiceChip(
                            label: const Text('Female',
                                style: TextStyle(fontSize: 11)),
                            selected: modalIsFemale,
                            onSelected: (_) => setDialogState(() {
                                  modalIsFemale = true;
                                  refreshVt();
                                })),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ibw != null
                          ? 'Weight: ${_cleanNumber(actualWt)} kg • IBW: ${ibw.toStringAsFixed(1)} kg • Target Vt = ${calcModalVt()} mL'
                          : 'Weight: ${_cleanNumber(actualWt)} kg • Enter Height (cm) for IBW Vt',
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: ClinicalColors.normalGreen),
                    ),
                    const Divider(height: 16),
                    const Text('PART A — RSI MEDICATIONS',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: ClinicalColors.emergencyRed)),
                    const SizedBox(height: 6),
                    buildRsiRow('1. Pre-Treatment:', 'Pre-Treatment'),
                    const SizedBox(height: 6),
                    buildRsiRow('2. Induction:', 'Induction'),
                    const SizedBox(height: 6),
                    buildRsiRow('3. Paralytic:', 'Paralytic'),
                    if (selectedRsi.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...selectedRsi.map((opt) => Row(
                            children: [
                              Expanded(
                                  child: Text(
                                      '• ${_stripOrderTag(formatRsiLine(opt, actualWt))}',
                                      style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600))),
                              IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.close, size: 15),
                                  onPressed: () => setDialogState(
                                      () => selectedRsi.remove(opt))),
                            ],
                          )),
                    ],
                    const Divider(height: 18),
                    const Text('PART B — POST-INTUBATION ORDERS',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: ClinicalColors.normalGreen)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                            child: TextField(
                                controller: ettSizeCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'ETT Size (mm)',
                                    isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: ettDepthCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Depth (cm)', isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: tubeChoice,
                            isDense: true,
                            decoration: const InputDecoration(
                                labelText: 'Gastric Tube', isDense: true),
                            items: ['NGT', 'OGT', 'None']
                                .map((e) =>
                                    DropdownMenuItem(value: e, child: Text(e)))
                                .toList(),
                            onChanged: (v) =>
                                setDialogState(() => tubeChoice = v ?? 'NGT'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ...[6.0, 7.0, 8.0].map((f) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text('${f.toInt()} mL/kg',
                                    style: const TextStyle(fontSize: 11)),
                                selected: modalMlPerKg == f,
                                onSelected: (_) => setDialogState(() {
                                  modalMlPerKg = f;
                                  refreshVt();
                                }),
                              ),
                            )),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: intubVentMode,
                            isDense: true,
                            decoration: const InputDecoration(
                                labelText: 'Mode', isDense: true),
                            items: ['AC/VC', 'SIMV', 'AC/PC']
                                .map((m) =>
                                    DropdownMenuItem(value: m, child: Text(m)))
                                .toList(),
                            onChanged: (v) => setDialogState(
                                () => intubVentMode = v ?? 'AC/VC'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: intubVtCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Vt (mL)', isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: intubRrCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'RR', isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: intubFio2Ctrl,
                                decoration: const InputDecoration(
                                    labelText: 'FiO2%', isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: intubPeepCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'PEEP', isDense: true))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_medBank.isNotEmpty)
                      Autocomplete<CustomMedication>(
                        displayStringForOption: _formatMedDisplayTitle,
                        optionsBuilder: (val) {
                          final q = val.text.trim().toLowerCase();
                          return q.isEmpty
                              ? _medBank
                              : _medBank.where((m) =>
                                  m.genericName.toLowerCase().contains(q) ||
                                  m.brandName.toLowerCase().contains(q));
                        },
                        onSelected: (med) => setDialogState(() {
                          if (!selectedPostMeds.any((x) => x.id == med.id)) {
                            selectedPostMeds.add(med);
                          }
                        }),
                        fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
                          controller: ctrl,
                          focusNode: focus,
                          decoration: const InputDecoration(
                              hintText: 'Add Sedation / Analgesia / PPI...',
                              prefixIcon: Icon(Icons.search, size: 18),
                              isDense: true),
                        ),
                      ),
                    ...selectedPostMeds.map((med) => Row(
                          children: [
                            Expanded(
                                child: Text(
                                    '• ${_buildFormattedMedOrderLines(med, overrideWeight: actualWt).join(" | ")}',
                                    style: const TextStyle(fontSize: 11.5))),
                            IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.close, size: 15),
                                onPressed: () => setDialogState(
                                    () => selectedPostMeds.remove(med))),
                          ],
                        )),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: ClinicalColors.emergencyRed,
                      foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Apply Intubation Orders')),
            ],
          );
        },
      ),
    );

    if (applied != true || !mounted || widget.orderSet == null) return;
    if (modalHeightCtrl.text.trim().isNotEmpty) {
      _heightCtrl.text = modalHeightCtrl.text.trim();
    }
    if (modalWeightCtrl.text.trim().isNotEmpty) {
      _weightCtrl.text = modalWeightCtrl.text.trim();
    }

    final updated = widget.orderSet!.copyWith();
    if (_heightCtrl.text.trim().isNotEmpty) {
      updated.admission['height_cm'] = _heightCtrl.text.trim();
    }
    final actualWt = _weightKg ?? 60.0;
    final ibw = calcModalIbw();

    updated.statMedications.removeWhere(_isRsiLine);
    for (final opt in selectedRsi) {
      updated.statMedications.add(formatRsiLine(opt, actualWt));
    }

    final ibwTag = ibw != null
        ? ' [IBW ${ibw.toStringAsFixed(1)} kg @ ${_cleanNumber(modalMlPerKg)} mL/kg]'
        : '';
    final intubO2 =
        'Intubation -> Mechanical Ventilator ($intubVentMode, Vt ${intubVtCtrl.text.trim()} mL$ibwTag, RR ${intubRrCtrl.text.trim()}/min, FiO2 ${intubFio2Ctrl.text.trim()}%, PEEP ${intubPeepCtrl.text.trim()} cmH2O, target SpO2 92-96%)';
    updated.nursing['o2_support'] = intubO2;
    _o2Ctrl.text = intubO2;
    updated.nursing['vitals'] =
        'Continuous ECG, SpO2, Waveform ETCO2; VS & Neuro (GCS, pupils) q15m x 1h, q30m x 2h, then q1h once stable; Strict Hourly I&O';

    updated.maintenanceMedications.removeWhere(_isPostIntubationLine);
    for (final med in selectedPostMeds) {
      for (final line in _buildFormattedMedOrderLines(med,
          overrideWeight: actualWt)) {
        updated.maintenanceMedications.add('POST-INTUB: $line');
      }
    }

    updated.specialOrders.removeWhere(_isPostIntubationLine);
    updated.specialOrders.addAll([
      'POST-INTUB: PRE-INTUBATION: Secure written informed consent for intubation & ICU care (or document life-saving rationale); pre-oxygenate with 100% O2 via NRBM/BVM x 3-5 mins; sniffing position / 30 deg HOB.',
      'POST-INTUB: ETT PLACEMENT: Insert ETT size ${ettSizeCtrl.text.trim()} mm, inflate cuff, secure at ${ettDepthCtrl.text.trim()} cm at lips/incisors; confirm via waveform/colorimetric ETCO2, bilateral breath sounds & absent epigastric sounds.',
      if (tubeChoice != 'None') 'POST-INTUB: Insert $tubeChoice post-intubation.',
      'POST-INTUB: VENT & AIRWAY CARE: Check ETT cuff pressure q8h (maintain 20-30 cmH2O), suction ETT PRN aseptically, chlorhexidine oral care, DVT & pressure ulcer prophylaxis.',
    ]);

    for (final lab in [
      'STAT PORTABLE CHEST AP (ETT & NGT)',
      '12 ECG',
      'ABG / VBG (20-30 MIN POST-VENT)'
    ]) {
      if (!updated.labsSelected.contains(lab)) updated.labsSelected.add(lab);
    }

    final finalUpdated = updated.copyWith(
      isEmergency: true,
      wof:
          'NOTIFY MD IMMEDIATELY FOR: SBP < 90 mmHg or MAP < 65 mmHg, HR < 50 or > 130 bpm, SpO2 < 90%, Peak Airway Pressure > 35 cmH2O, UO < 0.5 mL/kg/hr, or accidental extubation.',
    );

    setState(() {
      _forIntubation = true;
      _ventMode = intubVentMode;
      _ventMlPerKg = modalMlPerKg;
      _ventTvPinspCtrl.text = '${intubVtCtrl.text.trim()} mL';
      _ventRrCtrl.text = intubRrCtrl.text.trim();
      _ventPeepCtrl.text = intubPeepCtrl.text.trim();
      _ventFio2Ctrl.text = intubFio2Ctrl.text.trim();
    });
    widget.onOrderUpdated(finalUpdated);
  }

  void _addManualLabOrImaging() {
    if (widget.orderSet == null || _customLabCtrl.text.trim().isEmpty) return;
    final lab = _customLabCtrl.text.trim();
    final updated = widget.orderSet!.copyWith();
    if (!updated.labsSelected.contains(lab)) updated.labsSelected.add(lab);
    _labUnitOverrides[_labKey(lab)] = _newLabTargetUnit;
    updated.secondarySurvey['lab_unit_overrides'] = _encodeLabUnitOverrides();
    _customLabCtrl.clear();
    widget.onOrderUpdated(updated);
  }

  void _addSpecialOrderLine() {
    if (widget.orderSet == null || _specialOrderFreeCtrl.text.trim().isEmpty) {
      return;
    }
    final updated = widget.orderSet!.copyWith();
    updated.specialOrders.add(_specialOrderFreeCtrl.text.trim());
    _specialOrderFreeCtrl.clear();
    widget.onOrderUpdated(updated);
  }

  void _onSelectMedicationFromBank(CustomMedication med) {
    if (widget.orderSet == null) return;
    final lines = _buildFormattedMedOrderLines(med);
    final isStat = med.isEmergency ||
        med.route.toLowerCase().contains('drip') ||
        med.route.toLowerCase().contains('bolus');
    final updated = widget.orderSet!.copyWith();
    for (final line in lines) {
      isStat
          ? updated.statMedications.add(line)
          : updated.maintenanceMedications.add(line);
    }
    widget.onOrderUpdated(updated);
    _medSearchCtrl.clear();
    _medSearchFocus.unfocus();
    setState(() {});
  }

  void _syncOrderFields({bool? checked}) {
    if (widget.orderSet == null) return;
    final updated = _buildSyncedOrderSet().copyWith(
        attendingInformedChecked:
            checked ?? widget.orderSet!.attendingInformedChecked);
    widget.onOrderUpdated(updated);
  }

  void _openPdfPreview() async {
    if (widget.orderSet == null) return;
    final syncedOrder = _buildSyncedOrderSet();
    widget.onOrderUpdated(syncedOrder);
    await _savePhysicianProfile();
    if (_nameCtrl.text.trim().isNotEmpty) await _saveChartPerPatientName();
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          facilityTitle: _facilityCtrl.text.trim(),
          patientName: _nameCtrl.text.trim(),
          ageSex: _ageSexCtrl.text.trim(),
          room: _roomCtrl.text.trim(),
          weightKg: _weightKg,
          egfrMlMin: _egfrMlMin,
          dateTimeStr: _dateTimeCtrl.text.trim(),
          doctorName: _doctorNameCtrl.text.trim(),
          licenseNo: _licenseCtrl.text.trim(),
          attendingEmPhysician: _admittingDrCtrl.text.trim(),
          refusalNote: _refusalNoteCtrl.text.trim(),
          orderSet: syncedOrder,
          labUnitOrder: const ['poct', 'laboratory', 'radiology', 'respiratory'],
        ),
      ),
    );
  }

  Widget _buildRespiratorySettingsBox(String currentO2) {
    final lower = currentO2.toLowerCase();
    final isCpap = lower.startsWith('cpap');
    final isBipap = lower.startsWith('bipap');
    final isIntubation = lower.startsWith('intubation') || _forIntubation;
    final isMechVent =
        lower.startsWith('mechanical ventilator') || isIntubation;
    if (!isCpap && !isBipap && !isMechVent) return const SizedBox.shrink();

    final ibw = _computeIdealBodyWeightKg();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: (isIntubation
                ? ClinicalColors.emergencyRed
                : ClinicalColors.normalGreen)
            .withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: (isIntubation
                    ? ClinicalColors.emergencyRed
                    : ClinicalColors.normalGreen)
                .withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isCpap
                      ? 'CPAP Settings'
                      : isBipap
                          ? 'BiPAP Settings'
                          : 'Mechanical Ventilator Settings (Vt = IBW x mL/kg)',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: isIntubation
                          ? ClinicalColors.emergencyRed
                          : ClinicalColors.normalGreen),
                ),
              ),
              if (isIntubation)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: ClinicalColors.emergencyRed,
                      side:
                          const BorderSide(color: ClinicalColors.emergencyRed),
                      visualDensity: VisualDensity.compact),
                  onPressed: _openIntubationProtocolDialog,
                  icon: const Icon(Icons.edit_note, size: 16),
                  label: const Text('Edit RSI / Post-Intub',
                      style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (isCpap)
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: _cpapPeepCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _syncRespiratorySettings('CPAP'),
                      decoration: const InputDecoration(
                          labelText: 'PEEP (cmH2O)', isDense: true))),
              const SizedBox(width: 8),
              Expanded(
                  child: TextField(
                      controller: _cpapFio2Ctrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _syncRespiratorySettings('CPAP'),
                      decoration: const InputDecoration(
                          labelText: 'FiO2 (%)', isDense: true))),
            ]),
          if (isBipap)
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: _bipapIpapCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                      decoration: const InputDecoration(
                          labelText: 'IPAP', isDense: true))),
              const SizedBox(width: 6),
              Expanded(
                  child: TextField(
                      controller: _bipapEpapCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                      decoration: const InputDecoration(
                          labelText: 'EPAP', isDense: true))),
              const SizedBox(width: 6),
              Expanded(
                  child: TextField(
                      controller: _bipapFio2Ctrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                      decoration: const InputDecoration(
                          labelText: 'FiO2%', isDense: true))),
              const SizedBox(width: 6),
              Expanded(
                  child: TextField(
                      controller: _bipapRateCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                      decoration: const InputDecoration(
                          labelText: 'Backup RR', isDense: true))),
            ]),
          if (isMechVent) ...[
            Row(children: [
              Text(
                  ibw != null
                      ? 'IBW: ${ibw.toStringAsFixed(1)} kg • Vt:'
                      : 'Target Vt:',
                  style: const TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              ...[6.0, 7.0, 8.0].map((f) => Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('${f.toInt()} mL/kg',
                          style: const TextStyle(fontSize: 10.5)),
                      selected: _ventMlPerKg == f,
                      onSelected: (_) => setState(() {
                        _ventMlPerKg = f;
                        _recalculateVentVtFromHeight();
                      }),
                    ),
                  )),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: _ventMode,
                  isDense: true,
                  decoration:
                      const InputDecoration(labelText: 'Mode', isDense: true),
                  items: ['AC/VC', 'AC/PC', 'SIMV', 'PSV']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _ventMode = v);
                      _syncRespiratorySettings('Mechanical Ventilator');
                    }
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _ventTvPinspCtrl,
                  onChanged: (_) =>
                      _syncRespiratorySettings('Mechanical Ventilator'),
                  decoration: const InputDecoration(
                      labelText: 'TV (mL) / Pinsp', isDense: true),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: _ventRrCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) =>
                          _syncRespiratorySettings('Mechanical Ventilator'),
                      decoration: const InputDecoration(
                          labelText: 'RR', isDense: true))),
              const SizedBox(width: 6),
              Expanded(
                  child: TextField(
                      controller: _ventPeepCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) =>
                          _syncRespiratorySettings('Mechanical Ventilator'),
                      decoration: const InputDecoration(
                          labelText: 'PEEP', isDense: true))),
              const SizedBox(width: 6),
              Expanded(
                  child: TextField(
                      controller: _ventFio2Ctrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) =>
                          _syncRespiratorySettings('Mechanical Ventilator'),
                      decoration: const InputDecoration(
                          labelText: 'FiO2%', isDense: true))),
            ]),
          ],
          const SizedBox(height: 4),
          Text('Order line: $currentO2',
              style:
                  const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }

  Widget _buildMedicationBankSelector() {
    if (_medBank.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: ClinicalColors.emergencyRed.withOpacity(0.07),
            borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          const Expanded(
              child: Text(
                  'Medication Bank is empty. Add medications in Med Bank & Drip.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
          IconButton(
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: _loadMedBank),
        ]),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text('Select from Medication Bank (${_medBank.length} drugs):',
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
          const SizedBox(width: 4),
          InkWell(
              onTap: _loadMedBank,
              child: const Icon(Icons.refresh, size: 15)),
        ]),
        const SizedBox(height: 6),
        RawAutocomplete<CustomMedication>(
          textEditingController: _medSearchCtrl,
          focusNode: _medSearchFocus,
          displayStringForOption: _formatMedDisplayTitle,
          optionsBuilder: (val) {
            final q = val.text.trim().toLowerCase();
            if (q.isEmpty) return const Iterable<CustomMedication>.empty();
            return _medBank.where((m) =>
                m.genericName.toLowerCase().contains(q) ||
                m.brandName.toLowerCase().contains(q) ||
                m.route.toLowerCase().contains(q));
          },
          onSelected: _onSelectMedicationFromBank,
          fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
            controller: ctrl,
            focusNode: focus,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search Medication Bank...',
              prefixIcon: const Icon(Icons.search, size: 19),
              suffixIcon: ctrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        ctrl.clear();
                        setState(() {});
                      })
                  : null,
              isDense: true,
            ),
          ),
          optionsViewBuilder: (ctx, onSelected, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxHeight: 250, maxWidth: 500),
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: options.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, i) {
                    final med = options.elementAt(i);
                    final isStat = med.isEmergency ||
                        med.route.toLowerCase().contains('drip') ||
                        med.route.toLowerCase().contains('bolus');
                    return ListTile(
                      dense: true,
                      title: Text(_formatMedDisplayTitle(med),
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                      subtitle: Text(_formatMedSubtitle(med),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5)),
                      trailing: Text(isStat ? '+ STAT' : '+ Maint',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isStat
                                  ? ClinicalColors.emergencyRed
                                  : ClinicalColors.normalGreen)),
                      onTap: () => onSelected(med),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderLineList(
    List<MapEntry<int, String>> entries,
    String Function(String) w,
    void Function(int) onRemove, {
    void Function(int index, String newValue)? onEdit,
    String editTitle = 'Edit Order Line',
    bool stripTag = false,
    bool bold = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: entries
          .map((e) => Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        '• ${w(stripTag ? _stripOrderTag(e.value) : e.value)}',
                        style: TextStyle(
                          fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: 'Edit order line',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      onPressed: () => _editOrderLineDialog(
                        title: editTitle,
                        initialValue:
                            stripTag ? _stripOrderTag(e.value) : e.value,
                        onSave: (updatedLine) {
                          final upper = e.value.toUpperCase();
                          final finalLine = stripTag && upper.startsWith('RSI:')
                              ? 'RSI: $updatedLine'
                              : stripTag && upper.startsWith('POST-INTUB:')
                                  ? 'POST-INTUB: $updatedLine'
                                  : updatedLine;
                          onEdit(e.key, finalLine);
                        },
                      ),
                    ),
                  IconButton(
                    tooltip: 'Remove order line',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 15),
                    onPressed: () => onRemove(e.key),
                  ),
                ],
              ))
          .toList(),
    );
  }

  Widget _buildGroupedLabsSection(DoctorOrderSet o) {
    List<String> byUnit(_LabUnit u) =>
        o.labsSelected.where((lab) => _classifyLabUnit(lab) == u).toList();

    Widget buildUnitDropZone(String heading, _LabUnit unit, List<String> items) {
      return DragTarget<String>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (details) =>
            _assignLabToUnit(details.data, unit, o),
        builder: (context, candidateData, rejectedData) {
          final isHovering = candidateData.isNotEmpty;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isHovering
                  ? ClinicalColors.normalGreen.withOpacity(0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isHovering
                    ? ClinicalColors.normalGreen
                    : ClinicalColors.subtleBorder,
                width: isHovering ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        heading,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          color: ClinicalColors.inkPrimary,
                        ),
                      ),
                    ),
                    if (isHovering)
                      const Text(
                        'Drop here',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: ClinicalColors.normalGreen,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (items.isEmpty)
                  const Text(
                    'Drag a lab here or move from another unit',
                    style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: items.map((lab) {
                      final chipBody = Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border:
                              Border.all(color: ClinicalColors.subtleBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.drag_indicator,
                                size: 14, color: Colors.black54),
                            const SizedBox(width: 4),
                            Text(lab, style: const TextStyle(fontSize: 12)),
                            const SizedBox(width: 2),
                            PopupMenuButton<_LabUnit>(
                              tooltip: 'Move to unit',
                              padding: EdgeInsets.zero,
                              iconSize: 16,
                              itemBuilder: (_) => _LabUnit.values
                                  .map((target) => PopupMenuItem<_LabUnit>(
                                        value: target,
                                        enabled: target != unit,
                                        child: Text(
                                            'Move to ${_labUnitShortLabel(target)}'),
                                      ))
                                  .toList(),
                              onSelected: (target) =>
                                  _assignLabToUnit(lab, target, o),
                            ),
                            InkWell(
                              onTap: () {
                                final updated = o.copyWith();
                                updated.labsSelected.remove(lab);
                                _labUnitOverrides.remove(_labKey(lab));
                                updated.secondarySurvey['lab_unit_overrides'] =
                                    _encodeLabUnitOverrides();
                                widget.onOrderUpdated(updated);
                              },
                              child: const Padding(
                                padding: EdgeInsets.only(left: 2),
                                child: Icon(Icons.close, size: 15),
                              ),
                            ),
                          ],
                        ),
                      );

                      return Draggable<String>(
                        data: lab,
                        onDragStarted: () =>
                            setState(() => _draggingLabUnit = unit),
                        onDragEnd: (_) =>
                            setState(() => _draggingLabUnit = null),
                        feedback: Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(20),
                          child: chipBody,
                        ),
                        childWhenDragging:
                            Opacity(opacity: 0.4, child: chipBody),
                        child: chipBody,
                      );
                    }).toList(),
                  ),
              ],
            ),
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildUnitDropZone('1. POCT (Point of Care Testing)', _LabUnit.poct,
            byUnit(_LabUnit.poct)),
        buildUnitDropZone('2. Laboratory Unit', _LabUnit.laboratory,
            byUnit(_LabUnit.laboratory)),
        buildUnitDropZone('3. Radiology Unit', _LabUnit.radiology,
            byUnit(_LabUnit.radiology)),
        buildUnitDropZone('4. Respiratory Unit', _LabUnit.respiratory,
            byUnit(_LabUnit.respiratory)),
        if (_draggingLabUnit != null)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Tip: Drop onto any section border above, or use the menu icon on a chip.',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.orderSet;
    if (o == null) {
      return const Center(
          child: Text('Select or create a Doctors Order first.'));
    }

    String w(String raw) => DoctorOrderSet.resolveWeightTokens(raw, _weightKg);
    final currentVitalsLower = (o.nursing['vitals'] ?? '').toLowerCase();
    final currentO2 = o.nursing['o2_support'] ?? '';
    final extraRedSigns = o.highRiskRedSigns
        .where((s) => !_individualRedSigns.contains(s))
        .toList();

    final rsiEntries = o.statMedications
        .asMap()
        .entries
        .where((e) => _isRsiLine(e.value))
        .toList();
    final generalStatEntries = o.statMedications
        .asMap()
        .entries
        .where((e) => !_isRsiLine(e.value))
        .toList();
    final postIntubMedEntries = o.maintenanceMedications
        .asMap()
        .entries
        .where((e) => _isPostIntubationLine(e.value))
        .toList();
    final generalMaintEntries = o.maintenanceMedications
        .asMap()
        .entries
        .where((e) => !_isPostIntubationLine(e.value))
        .toList();
    final postIntubCareEntries = o.specialOrders
        .asMap()
        .entries
        .where((e) => _isPostIntubationLine(e.value))
        .toList();
    final generalSpecialEntries = o.specialOrders
        .asMap()
        .entries
        .where((e) => !_isPostIntubationLine(e.value))
        .toList();

    final rawSymptoms = (o.secondarySurvey['symptoms'] ?? '').trim();
    final displaySymptoms =
        rawSymptoms.toLowerCase().startsWith('built from local standing template')
            ? ''
            : rawSymptoms;
    final headToToeSummary = _formatHeadToToeSummary(o.secondarySurvey);

    final liveAlerts = ClinicalSafetyService.auditOrderBeforePrint(
        orderSet: o, weightKg: _weightKg, egfrMlMin: _egfrMlMin);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: ClinicalColors.subtleBorder))),
          child: Column(
            children: [
              Row(children: [
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: _facilityCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Form Title', isDense: true))),
                const SizedBox(width: 6),
                Expanded(
                    flex: 3,
                    child: TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Patient Name (Required to Save)',
                            isDense: true))),
                const SizedBox(width: 6),
                SizedBox(
                    width: 72,
                    child: TextField(
                        controller: _weightCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'Wt (kg)', isDense: true))),
                const SizedBox(width: 6),
                SizedBox(
                    width: 72,
                    child: TextField(
                        controller: _heightCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) {
                          setState(_recalculateVentVtFromHeight);
                          _syncHeaderAdmissionFields();
                        },
                        decoration: const InputDecoration(
                            labelText: 'Ht (cm)', isDense: true))),
                const SizedBox(width: 6),
                SizedBox(
                    width: 74,
                    child: TextField(
                        controller: _egfrCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'eGFR', isDense: true))),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: _ageSexCtrl,
                        onChanged: (_) => setState(() {
                              _recalculateVentVtFromHeight();
                              if (_detectMinorOrComatose() &&
                                  !_isComatoseOrMinor &&
                                  _selectedRefusalTypes.isNotEmpty) {
                                _isComatoseOrMinor = true;
                                _refreshRefusalNoteAndSync();
                              }
                            }),
                        decoration: const InputDecoration(
                            labelText: 'Age / Sex', isDense: true))),
                const SizedBox(width: 6),
                Expanded(
                    flex: 3,
                    child: TextField(
                        controller: _roomCtrl,
                        onChanged: (_) => _syncHeaderAdmissionFields(),
                        decoration: const InputDecoration(
                            labelText: 'Room / Unit', isDense: true))),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: _dispositionOptions
                            .contains(_dispositionCtrl.text.trim())
                        ? _dispositionCtrl.text.trim()
                        : null,
                    isDense: true,
                    decoration: const InputDecoration(
                        labelText: 'Disposition', isDense: true),
                    items: _dispositionOptions
                        .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _dispositionCtrl.text = v);
                        _syncHeaderAdmissionFields();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _dateTimeCtrl,
                    decoration: InputDecoration(
                      labelText: 'Date & Time',
                      isDense: true,
                      suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            icon: const Icon(Icons.update, size: 18),
                            onPressed: () => setState(() => _dateTimeCtrl.text =
                                DateFormat('MM/dd/yyyy HH:mm')
                                    .format(DateTime.now()))),
                        IconButton(
                            icon: const Icon(Icons.calendar_today, size: 16),
                            onPressed: _pickCustomDateTime),
                      ]),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    flex: 3,
                    child: TextField(
                        controller: _doctorNameCtrl,
                        onChanged: (_) => _savePhysicianProfile(),
                        decoration: const InputDecoration(
                            labelText: 'Ordering Doctor', isDense: true))),
                const SizedBox(width: 6),
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: _licenseCtrl,
                        onChanged: (_) => _savePhysicianProfile(),
                        decoration: const InputDecoration(
                            labelText: 'License No.', isDense: true))),
                const SizedBox(width: 6),
                Expanded(
                    flex: 3,
                    child: TextField(
                        controller: _admittingDrCtrl,
                        onChanged: (_) {
                          _savePhysicianProfile();
                          _syncHeaderAdmissionFields();
                        },
                        decoration: const InputDecoration(
                            labelText: 'Admitting Physician', isDense: true))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final edited = await Navigator.push<DoctorOrderSet>(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ManualOrderBuilderScreen(
                              initialOrderSet: _buildSyncedOrderSet())),
                    );
                    if (edited != null) {
                      setState(() {
                        final r = (edited.admission['room'] ?? '').trim();
                        final d =
                            (edited.admission['disposition'] ?? '').trim();
                        final s = (edited.admission['service'] ?? '').trim();
                        if (r.isNotEmpty) _roomCtrl.text = r;
                        if (d.isNotEmpty) _dispositionCtrl.text = d;
                        if (s.isNotEmpty && !s.contains('______')) {
                          _admittingDrCtrl.text = s;
                        }
                        final o2Sync = edited.nursing['o2_support'] ?? '';
                        if (o2Sync.isNotEmpty) _o2Ctrl.text = o2Sync;
                        _decodeLabUnitOverrides(
                            (edited.secondarySurvey['lab_unit_overrides'] ??
                                    '')
                                .toString());
                      });
                      widget.onOrderUpdated(edited);
                    }
                  },
                  icon: const Icon(Icons.checklist, size: 17),
                  label: const Text('Edit ABCDE & Full Orders'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: ClinicalColors.normalGreen,
                      foregroundColor: Colors.white),
                  onPressed: _saveChartPerPatientName,
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Save Chart'),
                ),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: ClinicalColors.emergencyRed,
                      foregroundColor: Colors.white),
                  onPressed: _openPdfPreview,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Preview & Print'),
                ),
              ]),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _MinimalSectionCard(
                title:
                    'MEDICATION GUARDRAILS (DOSE, ROUTE, WEIGHT & AKI/CKD eGFR)',
                accent: liveAlerts.isEmpty
                    ? ClinicalColors.normalGreen
                    : ClinicalColors.emergencyRed,
                child: liveAlerts.isEmpty
                    ? const Text(
                        'All medication dose, route, weight cross-check, and AKI/CKD eGFR checks clear.',
                        style: TextStyle(
                            fontSize: 12,
                            color: ClinicalColors.normalGreen,
                            fontWeight: FontWeight.w600))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: liveAlerts
                            .map((al) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                      '[${al.category}] ${al.title}: ${al.detail} ${al.suggestedAdjustment}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: ClinicalColors.emergencyRed)),
                                ))
                            .toList(),
                      ),
              ),
              _MinimalSectionCard(
                title: 'HIGH-RISK RED SIGNS',
                accent: ClinicalColors.emergencyRed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: ['Red', 'Yellow', 'Green']
                          .map((cat) => Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text('Triage: $cat',
                                      style: const TextStyle(fontSize: 11.5)),
                                  selected: o.triageCategory == cat,
                                  onSelected: (_) => widget.onOrderUpdated(
                                      o.copyWith(triageCategory: cat)),
                                ),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [..._individualRedSigns, ...extraRedSigns]
                          .map((sign) => FilterChip(
                                label: Text(sign,
                                    style: const TextStyle(fontSize: 11)),
                                selected: o.highRiskRedSigns.contains(sign),
                                checkmarkColor: ClinicalColors.emergencyRed,
                                selectedColor: ClinicalColors.emergencyRed
                                    .withOpacity(0.14),
                                onSelected: (v) => _toggleRedSign(sign, v),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: TextField(
                              controller: _customRedSignCtrl,
                              decoration: const InputDecoration(
                                  hintText: 'Add custom high-risk sign...',
                                  isDense: true))),
                      const SizedBox(width: 8),
                      FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: ClinicalColors.emergencyRed,
                              foregroundColor: Colors.white),
                          onPressed: _addEncodedRedSign,
                          child: const Text('+ Add Sign')),
                    ]),
                  ],
                ),
              ),
              _MinimalSectionCard(
                title: 'PROGRESS NOTES / ASSESSMENT',
                accent: o.isEmergency
                    ? ClinicalColors.emergencyRed
                    : ClinicalColors.normalGreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('1. Primary Survey (ABCDE):',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    Text('A (Airway): ${o.primarySurvey['airway'] ?? ''}'),
                    Text(
                        'B (Breathing): ${o.primarySurvey['breathing'] ?? ''}'),
                    Text(
                        'C (Circulation): ${o.primarySurvey['circulation'] ?? ''}'),
                    Text(
                        'D (Disability): ${o.primarySurvey['disability'] ?? ''}'),
                    Text('E (Exposure): ${o.primarySurvey['exposure'] ?? ''}'),
                    const Divider(height: 14),
                    const Text('2. Secondary Survey (SAMPLE History):',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    Text(
                        'S: $displaySymptoms | A: ${o.secondarySurvey['allergies'] ?? 'NKDA'} | M: ${o.secondarySurvey['medications'] ?? ''} | P: ${o.secondarySurvey['past_history'] ?? ''} | L: ${o.secondarySurvey['last_meal'] ?? ''} | E: ${o.secondarySurvey['events'] ?? ''}'),
                    if (headToToeSummary.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Head-to-Toe: $headToToeSummary',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (currentO2.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'O2 Support: $currentO2',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    const Divider(height: 14),
                    const Text('3. Previous Laboratories and Imaging:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _prevLabsCtrl,
                      maxLines: 2,
                      onChanged: (_) => _syncOrderFields(),
                      decoration: const InputDecoration(
                          hintText:
                              'Enter previous laboratories and imaging results...',
                          isDense: true),
                    ),
                    const Divider(height: 14),
                    Text('4. Diagnosis: ${o.workingImpression}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (o.coManagement.trim().isNotEmpty)
                      Text('Co-Management: ${o.coManagement}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    const Divider(height: 14),
                    const Text(
                        '5. Refusal / Medicolegal Documentation (HAMA, DNR, DNI, Treatment Refusal):',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: ClinicalColors.emergencyRed)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _refusalOptions
                          .map((opt) => FilterChip(
                                label: Text(opt,
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600)),
                                selected: _selectedRefusalTypes.contains(opt),
                                checkmarkColor: ClinicalColors.emergencyRed,
                                selectedColor: ClinicalColors.emergencyRed
                                    .withOpacity(0.14),
                                onSelected: (val) => setState(() {
                                  if (val) {
                                    _selectedRefusalTypes.add(opt);
                                    if (_detectMinorOrComatose()) {
                                      _isComatoseOrMinor = true;
                                    }
                                  } else {
                                    _selectedRefusalTypes.remove(opt);
                                  }
                                  _refreshRefusalNoteAndSync();
                                }),
                              ))
                          .toList(),
                    ),
                    if (_selectedRefusalTypes.isNotEmpty) ...[
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: ClinicalColors.emergencyRed,
                        value: _isComatoseOrMinor,
                        onChanged: (val) => setState(() {
                          _isComatoseOrMinor = val ?? false;
                          _refreshRefusalNoteAndSync();
                        }),
                        title: const Text(
                            "Patient is comatose or minor (<18 yrs) — document as Patient's family/relatives",
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600)),
                      ),
                      TextField(
                        controller: _refusalNoteCtrl,
                        maxLines: 3,
                        onChanged: (_) => _syncOrderFields(),
                        decoration: const InputDecoration(
                            labelText: 'Refusal Documentation in Progress Note',
                            isDense: true),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                        '6. Physician: ${_doctorNameCtrl.text.trim()} (PRC Lic. No. ${_licenseCtrl.text.trim()})',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              _MinimalSectionCard(
                title: 'O2 SUPPORT & VITALS MONITORING',
                accent: ClinicalColors.normalGreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('O2 Support:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _quickO2Checkboxes.map((opt) {
                        final lowerO2 = currentO2.toLowerCase();
                        final selected = (opt.startsWith('Room Air') &&
                                lowerO2.startsWith('room air')) ||
                            (opt == 'CPAP' && lowerO2.startsWith('cpap')) ||
                            (opt == 'BiPAP' && lowerO2.startsWith('bipap')) ||
                            (opt == 'Mechanical Ventilator' &&
                                lowerO2.startsWith('mechanical ventilator')) ||
                            (opt == 'Intubation' &&
                                (lowerO2.startsWith('intubation') ||
                                    _forIntubation)) ||
                            currentO2 == opt;
                        return FilterChip(
                          label: Text(opt,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: opt == 'Intubation'
                                      ? FontWeight.w700
                                      : FontWeight.normal,
                                  color: opt == 'Intubation'
                                      ? ClinicalColors.emergencyRed
                                      : null)),
                          selected: selected,
                          onSelected: (_) => _selectO2Checkbox(opt),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _o2Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'O2 Support Order Line',
                        isDense: true,
                      ),
                      onChanged: (val) {
                        final updated = o.copyWith();
                        updated.nursing['o2_support'] = val;
                        widget.onOrderUpdated(updated);
                      },
                    ),
                    _buildRespiratorySettingsBox(currentO2),
                    const SizedBox(height: 8),
                    const Text('Monitoring & I&O:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _quickMonitoringCheckboxes
                          .map((opt) => FilterChip(
                                label: Text(opt,
                                    style: const TextStyle(fontSize: 11.5)),
                                selected: currentVitalsLower
                                    .contains(opt.toLowerCase()),
                                onSelected: (v) =>
                                    _toggleMonitoringCheckbox(opt, v),
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ),
              _MinimalSectionCard(
                title: 'LABORATORY & IMAGING',
                accent: ClinicalColors.normalGreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: TextField(
                              controller: _customLabCtrl,
                              decoration: const InputDecoration(
                                  hintText: 'Add lab or imaging...',
                                  isDense: true))),
                      const SizedBox(width: 8),
                      DropdownButton<_LabUnit>(
                        value: _newLabTargetUnit,
                        items: _LabUnit.values
                            .map((u) => DropdownMenuItem(
                                value: u, child: Text(_labUnitShortLabel(u))))
                            .toList(),
                        onChanged: (u) {
                          if (u != null) setState(() => _newLabTargetUnit = u);
                        },
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: ClinicalColors.normalGreen,
                              foregroundColor: Colors.white),
                          onPressed: _addManualLabOrImaging,
                          child: const Text('+ Add Lab')),
                    ]),
                    _buildGroupedLabsSection(o),
                  ],
                ),
              ),
              if (rsiEntries.isNotEmpty)
                _MinimalSectionCard(
                  title: 'RAPID SEQUENCE INTUBATION (RSI) MEDICATIONS',
                  accent: ClinicalColors.emergencyRed,
                  child: _buildOrderLineList(
                    rsiEntries,
                    w,
                    (idx) {
                      final u = o.copyWith();
                      u.statMedications.removeAt(idx);
                      widget.onOrderUpdated(u);
                    },
                    editTitle: 'Edit RSI Medication Order',
                    onEdit: (idx, newLine) {
                      final u = o.copyWith();
                      u.statMedications[idx] = newLine;
                      widget.onOrderUpdated(u);
                    },
                    stripTag: true,
                    bold: true,
                  ),
                ),
              if (postIntubMedEntries.isNotEmpty ||
                  postIntubCareEntries.isNotEmpty)
                _MinimalSectionCard(
                  title: 'POST-INTUBATION ORDERS (AIRWAY, SEDATION & CARE)',
                  accent: ClinicalColors.normalGreen,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (postIntubCareEntries.isNotEmpty)
                        _buildOrderLineList(
                          postIntubCareEntries,
                          w,
                          (idx) {
                            final u = o.copyWith();
                            u.specialOrders.removeAt(idx);
                            widget.onOrderUpdated(u);
                          },
                          editTitle: 'Edit Post-Intubation Care Order',
                          onEdit: (idx, newLine) {
                            final u = o.copyWith();
                            u.specialOrders[idx] = newLine;
                            widget.onOrderUpdated(u);
                          },
                          stripTag: true,
                        ),
                      if (postIntubMedEntries.isNotEmpty)
                        _buildOrderLineList(
                          postIntubMedEntries,
                          w,
                          (idx) {
                            final u = o.copyWith();
                            u.maintenanceMedications.removeAt(idx);
                            widget.onOrderUpdated(u);
                          },
                          editTitle: 'Edit Post-Intubation Medication Order',
                          onEdit: (idx, newLine) {
                            final u = o.copyWith();
                            u.maintenanceMedications[idx] = newLine;
                            widget.onOrderUpdated(u);
                          },
                          stripTag: true,
                        ),
                    ],
                  ),
                ),
              _MinimalSectionCard(
                title: 'MEDICATIONS & IV FLUIDS (FROM MEDICATION BANK)',
                accent: ClinicalColors.emergencyRed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMedicationBankSelector(),
                    const SizedBox(height: 10),
                    const Text('STAT / Emergency Medications:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: ClinicalColors.emergencyRed)),
                    _buildOrderLineList(
                      generalStatEntries,
                      w,
                      (idx) {
                        final u = o.copyWith();
                        u.statMedications.removeAt(idx);
                        widget.onOrderUpdated(u);
                      },
                      editTitle: 'Edit STAT Medication Order',
                      onEdit: (idx, newLine) {
                        final u = o.copyWith();
                        u.statMedications[idx] = newLine;
                        widget.onOrderUpdated(u);
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text('IV Fluids & Maintenance Medications:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: ClinicalColors.normalGreen)),
                    _buildOrderLineList(
                      o.ivFluids.asMap().entries.toList(),
                      w,
                      (idx) {
                        final u = o.copyWith();
                        u.ivFluids.removeAt(idx);
                        widget.onOrderUpdated(u);
                      },
                      editTitle: 'Edit IV Fluid Order',
                      onEdit: (idx, newLine) {
                        final u = o.copyWith();
                        u.ivFluids[idx] = newLine;
                        widget.onOrderUpdated(u);
                      },
                    ),
                    _buildOrderLineList(
                      generalMaintEntries,
                      w,
                      (idx) {
                        final u = o.copyWith();
                        u.maintenanceMedications.removeAt(idx);
                        widget.onOrderUpdated(u);
                      },
                      editTitle: 'Edit Maintenance Medication Order',
                      onEdit: (idx, newLine) {
                        final u = o.copyWith();
                        u.maintenanceMedications[idx] = newLine;
                        widget.onOrderUpdated(u);
                      },
                    ),
                  ],
                ),
              ),
              _MinimalSectionCard(
                title: 'SPECIAL ORDERS & REASSESSMENT',
                accent: ClinicalColors.inkPrimary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: TextField(
                              controller: _specialOrderFreeCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                  hintText: 'Type special orders...',
                                  isDense: true))),
                      const SizedBox(width: 8),
                      FilledButton(
                          onPressed: _addSpecialOrderLine,
                          child: const Text('+ Add')),
                    ]),
                    const SizedBox(height: 8),
                    _buildOrderLineList(
                      generalSpecialEntries,
                      w,
                      (idx) {
                        final u = o.copyWith();
                        u.specialOrders.removeAt(idx);
                        widget.onOrderUpdated(u);
                      },
                      editTitle: 'Edit Special Order',
                      onEdit: (idx, newLine) {
                        final u = o.copyWith();
                        u.specialOrders[idx] = newLine;
                        widget.onOrderUpdated(u);
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _reassessmentCtrl,
                      maxLines: 2,
                      onChanged: (_) => _syncOrderFields(),
                      decoration: const InputDecoration(
                          labelText: 'Reassessment / Repeat Vitals',
                          isDense: true),
                    ),
                    const Divider(height: 12),
                    Text('WOF: ${o.wof}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: ClinicalColors.emergencyRed)),
                  ],
                ),
              ),
              _MinimalSectionCard(
                title: 'CO-MANAGEMENT & ATTENDING PHYSICIAN NOTIFICATION',
                accent: ClinicalColors.normalGreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _coMgmtCtrl,
                      onChanged: (_) => _syncOrderFields(),
                      decoration: const InputDecoration(
                          labelText:
                              'Co-management (Physician name, then service)',
                          isDense: true),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: ClinicalColors.normalGreen,
                      value: o.attendingInformedChecked,
                      onChanged: (val) =>
                          _syncOrderFields(checked: val ?? false),
                      title: const Text(
                          'Attending Physician Dr. (Name) informed at (Time)',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    Row(children: [
                      Expanded(
                          flex: 3,
                          child: TextField(
                              controller: _informedDrCtrl,
                              onChanged: (_) => _syncOrderFields(),
                              decoration: const InputDecoration(
                                  labelText: 'Dr. (Name)', isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _informedTimeCtrl,
                          onChanged: (_) => _syncOrderFields(),
                          decoration: InputDecoration(
                            labelText: 'At (Time)',
                            isDense: true,
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.access_time, size: 18),
                              onPressed: () {
                                _informedTimeCtrl.text =
                                    DateFormat('HH:mm').format(DateTime.now());
                                _syncOrderFields();
                              },
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RsiDrugOption {
  final String id, phase, chipLabel, drugName, doseUnit, concUnit, route;
  final double mkDose, concPerMl;
  final double? maxDoseCap;
  final String? clinicalNote;

  const _RsiDrugOption(
    this.id,
    this.phase,
    this.chipLabel,
    this.drugName,
    this.mkDose,
    this.doseUnit,
    this.concPerMl,
    this.concUnit,
    this.route, {
    this.maxDoseCap,
    this.clinicalNote,
  });
}

class _MinimalSectionCard extends StatelessWidget {
  final String title;
  final Color accent;
  final Widget child;

  const _MinimalSectionCard({
    required this.title,
    required this.accent,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 14,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 0.3,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

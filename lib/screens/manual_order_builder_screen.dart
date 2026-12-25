import 'package:flutter/material.dart';
import '../models/medication_model.dart';
import '../models/order_set_model.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';

enum _LabUnit { poct, laboratory, radiology, respiratory }

class ManualOrderBuilderScreen extends StatefulWidget {
  final DoctorOrderSet? initialOrderSet;

  const ManualOrderBuilderScreen({
    super.key,
    this.initialOrderSet,
  });

  @override
  State<ManualOrderBuilderScreen> createState() =>
      _ManualOrderBuilderScreenState();
}

class _ManualOrderBuilderScreenState extends State<ManualOrderBuilderScreen> {
  late DoctorOrderSet _draft;

  late TextEditingController _impressionCtrl;
  late TextEditingController _coMgmtCtrl;
  late TextEditingController _airwayCtrl;
  late TextEditingController _breathingCtrl;
  late TextEditingController _circulationCtrl;
  late TextEditingController _disabilityCtrl;
  late TextEditingController _exposureCtrl;

  late TextEditingController _symptomsCtrl;
  late TextEditingController _allergiesCtrl;
  late TextEditingController _medicationsCtrl;
  late TextEditingController _pastHistoryCtrl;
  late TextEditingController _lastMealCtrl;
  late TextEditingController _eventsCtrl;
  late TextEditingController _headToToeAbnormalCtrl;

  late TextEditingController _roomCtrl;
  late TextEditingController _dispositionCtrl;
  late TextEditingController _serviceCtrl;

  late TextEditingController _o2SupportCtrl;
  late TextEditingController _vitalsCtrl;
  late TextEditingController _dietCtrl;
  late TextEditingController _activityCtrl;

  final _customLabCtrl = TextEditingController();
  final _statSearchCtrl = TextEditingController();
  final _statSearchFocus = FocusNode();
  final _statManualCtrl = TextEditingController();

  final _maintSearchCtrl = TextEditingController();
  final _maintSearchFocus = FocusNode();
  final _maintManualCtrl = TextEditingController();

  final _ivFluidManualCtrl = TextEditingController();
  final _specialOrderCtrl = TextEditingController();
  late TextEditingController _wofCtrl;

  List<CustomMedication> _medBank = [];

  // WHO Primary Survey & GCS state
  final Set<String> _whoChecks = {};
  int _gcsEye = 4;
  int _gcsVerbal = 5;
  int _gcsMotor = 6;
  bool _gcsQualified = false;

  // Head-to-Toe state (after SAMPLE)
  final Set<String> _normalSystems = {};

  static const Map<String, List<String>> _whoPrimaryOptions = {
    'A': [
      'Patent airway',
      'Threatened / obstructed airway',
      'Adjunct / ETT in place',
    ],
    'B': [
      'Normal work of breathing',
      'Tachypnea / distress',
      'SpO2 < 94% / abnormal breath sounds',
    ],
    'C': [
      'Strong pulses / warm perfusion',
      'Shock / poor perfusion',
      'Active bleeding',
    ],
    'D': [
      'Alert (A)',
      'Voice (V)',
      'Pain (P)',
      'Unresponsive (U)',
      'Focal deficit / seizure',
    ],
    'E': [
      'Exposed & temperature controlled',
      'Fever / hypothermia noted',
    ],
  };

  static const List<(String, String)> _headToToeSystems = [
    ('general', 'General'),
    ('neuro', 'Neuro/Psych'),
    ('heent', 'HEENT'),
    ('neck_cspine', 'Neck/C-spine'),
    ('respiratory', 'Respiratory'),
    ('cardiac', 'Cardiac'),
    ('abdomen', 'Abdomen'),
    ('pelvis', 'Pelvis'),
    ('gu_rectal', 'GU/Rectal'),
    ('msk', 'MSK'),
    ('skin', 'Skin'),
  ];

  List<_LabUnit> _labUnitOrder = [
    _LabUnit.poct,
    _LabUnit.laboratory,
    _LabUnit.radiology,
    _LabUnit.respiratory,
  ];
  bool _reorderLabsMode = false;
  final Map<_LabUnit, List<String>> _unitItemOrder = {
    _LabUnit.poct: ['12 ECG', 'POCUS', 'PREGNANCY TEST'],
    _LabUnit.laboratory: [
      'CBC, PLATELET COUNT',
      'BLOOD TYPING',
      'TROP I',
      'S. CREATININE',
      'S. BUN',
      'PRO-BNP',
      'CBG',
      'S. ELECTROLYTES (NA, K, CL)',
      'S. MG, ICAL',
      'PT/PTT',
      'ALT/AST',
      'ALKA PHOS',
      'BILIRUBIN',
      'ALBUMIN',
      'URINALYSIS',
      'STOOL EXAM',
      'BLOOD CULTURE & SENSITIVITY',
    ],
    _LabUnit.radiology: [
      'CHEST AP',
      'UTZ WHOLE ABDOMEN',
      'PELVIS AP',
      'CRANIUM PLAIN CT',
    ],
    _LabUnit.respiratory: [
      'ABG / VBG',
    ],
  };

  static const _commonLabs = [
    '12 ECG',
    'POCUS',
    'PREGNANCY TEST',
    'CBC, PLATELET COUNT',
    'BLOOD TYPING',
    'TROP I',
    'S. CREATININE',
    'S. BUN',
    'PRO-BNP',
    'CBG',
    'S. ELECTROLYTES (NA, K, CL)',
    'S. MG, ICAL',
    'PT/PTT',
    'ALT/AST',
    'ALKA PHOS',
    'BILIRUBIN',
    'ALBUMIN',
    'URINALYSIS',
    'STOOL EXAM',
    'BLOOD CULTURE & SENSITIVITY',
    'CHEST AP',
    'UTZ WHOLE ABDOMEN',
    'PELVIS AP',
    'CRANIUM PLAIN CT',
    'ABG / VBG',
  ];

  static const _o2Options = [
    'Room Air (O2 ONLY if SpO2 < 94%)',
    'O2 via Nasal Cannula 2-4 LPM',
    'O2 via Face Mask 6-10 LPM',
    'O2 via NRBM 10-15 LPM',
    'CPAP (FiO2 60%, PEEP 7 cmH2O)',
    'BiPAP (IPAP 12 / EPAP 6)',
    'Mechanical Ventilator (AC/VC)',
  ];

  static const _vitalsOptions = [
    'Hook to Cardiac Monitor',
    'Continuous Pulse Oximetry',
    'Vitals Q15 min',
    'Vitals Q30 min',
    'Vitals Q1 hr',
    'Vitals Q4 hrs',
    'Strict Hourly I&O',
    'I&O Qshift',
  ];

  static const _dietOptions = [
    'NPO',
    'NPO except medications',
    'DAT (Diet as Tolerated)',
    'Low Salt, Low Fat Diet',
    'Soft / Non-irritating Diet',
    'Diabetic Diet',
  ];

  TextEditingController _textCtrl(Object? value, {String fallback = ''}) {
    if (value == null) return TextEditingController(text: fallback);
    if (value is List) {
      final items = <String>[];
      for (final e in value) {
        final s = '$e'.trim();
        if (s.isNotEmpty) items.add(s);
      }
      return TextEditingController(
          text: items.isEmpty ? fallback : items.join(', '));
    }
    final s = '$value';
    return TextEditingController(text: s.isEmpty ? fallback : s);
  }

  @override
  void initState() {
    super.initState();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final fallback = DoctorOrderSet(
      id: 'manual_new',
      category: 'General',
      title: 'Manual Doctors Order',
      workingImpression: '',
      triageCategory: 'Yellow',
      isEmergency: false,
      updatedAt: nowIso,
      primarySurvey: {
        'airway': '',
        'breathing': '',
        'circulation': '',
        'disability': '',
        'exposure': '',
      },
      secondarySurvey: {
        'symptoms': '',
        'allergies': 'NKDA',
        'medications': '',
        'past_history': '',
        'last_meal': '',
        'events': '',
      },
      admission: {
        'room': 'ER / CCU',
        'disposition': 'Admit',
        'service': '',
      },
      nursing: {
        'o2_support': '',
        'vitals': '',
        'diet': '',
        'activity': '',
      },
      labsSelected: [],
      statMedications: [],
      ivFluids: [],
      maintenanceMedications: [],
      specialOrders: [],
      referrals: '',
      highRiskRedSigns: [],
      wof: '',
    );
    _draft = (widget.initialOrderSet ?? fallback).copyWith();

    final primary = Map<String, dynamic>.from(_draft.primarySurvey);
    final secondary = Map<String, dynamic>.from(_draft.secondarySurvey);
    final admission = Map<String, dynamic>.from(_draft.admission);
    final nursing = Map<String, dynamic>.from(_draft.nursing);

    _impressionCtrl = _textCtrl(_draft.workingImpression);
    _coMgmtCtrl = _textCtrl(_draft.coManagement);
    _airwayCtrl = _textCtrl(primary['airway']);
    _breathingCtrl = _textCtrl(primary['breathing']);
    _circulationCtrl = _textCtrl(primary['circulation']);
    _disabilityCtrl = _textCtrl(primary['disability']);
    _exposureCtrl = _textCtrl(primary['exposure']);

    _symptomsCtrl = _textCtrl(secondary['symptoms']);
    _allergiesCtrl = _textCtrl(secondary['allergies'], fallback: 'NKDA');
    _medicationsCtrl = _textCtrl(secondary['medications']);
    _pastHistoryCtrl = _textCtrl(secondary['past_history']);
    _lastMealCtrl = _textCtrl(secondary['last_meal']);
    _eventsCtrl = _textCtrl(secondary['events']);
    _headToToeAbnormalCtrl = _textCtrl(secondary['head_to_toe_abnormal']);

    _whoChecks.addAll(
      (secondary['who_primary_checks'] ?? '')
          .toString()
          .split('|')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty),
    );
    _normalSystems.addAll(
      (secondary['head_to_toe_normal_systems'] ?? '')
          .toString()
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty),
    );
    _gcsEye = int.tryParse((secondary['gcs_e'] ?? '4').toString()) ?? 4;
    _gcsVerbal = int.tryParse((secondary['gcs_v'] ?? '5').toString()) ?? 5;
    _gcsMotor = int.tryParse((secondary['gcs_m'] ?? '6').toString()) ?? 6;
    _gcsQualified = (secondary['gcs_qualified'] ?? 'false').toString() == 'true';

    _roomCtrl = _textCtrl(admission['room']);
    _dispositionCtrl = _textCtrl(admission['disposition'], fallback: 'Admit');
    _serviceCtrl = _textCtrl(admission['service']);

    _o2SupportCtrl = _textCtrl(nursing['o2_support']);
    _vitalsCtrl = _textCtrl(nursing['vitals']);
    _dietCtrl = _textCtrl(nursing['diet']);
    _activityCtrl = _textCtrl(nursing['activity']);
    _wofCtrl = _textCtrl(_draft.wof);

    _seedCustomLabsIntoUnits();
    _loadMedBank();
  }

  void _seedCustomLabsIntoUnits() {
    for (final lab in _draft.labsSelected) {
      final unit = _classifyLabUnit(lab);
      final list = _unitItemOrder[unit]!;
      if (!list.any((e) => e.toUpperCase() == lab.toUpperCase())) {
        list.add(lab);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _impressionCtrl,
      _coMgmtCtrl,
      _airwayCtrl,
      _breathingCtrl,
      _circulationCtrl,
      _disabilityCtrl,
      _exposureCtrl,
      _symptomsCtrl,
      _allergiesCtrl,
      _medicationsCtrl,
      _pastHistoryCtrl,
      _lastMealCtrl,
      _eventsCtrl,
      _headToToeAbnormalCtrl,
      _roomCtrl,
      _dispositionCtrl,
      _serviceCtrl,
      _o2SupportCtrl,
      _vitalsCtrl,
      _dietCtrl,
      _activityCtrl,
      _customLabCtrl,
      _statSearchCtrl,
      _statManualCtrl,
      _maintSearchCtrl,
      _maintManualCtrl,
      _ivFluidManualCtrl,
      _specialOrderCtrl,
      _wofCtrl,
    ]) {
      c.dispose();
    }
    _statSearchFocus.dispose();
    _maintSearchFocus.dispose();
    super.dispose();
  }

  void _appendChipToField(TextEditingController ctrl, String label) {
    final current = ctrl.text.trim();
    if (current.isEmpty) {
      ctrl.text = label;
      return;
    }
    final parts = current
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.any((p) => p.toLowerCase() == label.toLowerCase())) {
      parts.removeWhere((p) => p.toLowerCase() == label.toLowerCase());
      ctrl.text = parts.join(', ');
    } else {
      parts.add(label);
      ctrl.text = parts.join(', ');
    }
  }

  void _toggleWhoCheck(String letter, String item) {
    setState(() {
      if (_whoChecks.contains(item)) {
        _whoChecks.remove(item);
      } else {
        _whoChecks.add(item);
      }
      final targetCtrl = switch (letter) {
        'A' => _airwayCtrl,
        'B' => _breathingCtrl,
        'C' => _circulationCtrl,
        'D' => _disabilityCtrl,
        _ => _exposureCtrl,
      };
      _appendChipToField(targetCtrl, item);
    });
  }

  void _updateGcs({int? eye, int? verbal, int? motor, bool? qualified}) {
    setState(() {
      if (eye != null) _gcsEye = eye;
      if (verbal != null) _gcsVerbal = verbal;
      if (motor != null) _gcsMotor = motor;
      if (qualified != null) _gcsQualified = qualified;
      final total = _gcsEye + _gcsVerbal + _gcsMotor;
      final qTag = _gcsQualified ? '*' : '';
      final gcsSummary =
          'GCS $total/15$qTag (E$_gcsEye V$_gcsVerbal M$_gcsMotor)';
      final current = _disabilityCtrl.text.trim();
      if (current.isEmpty || current.startsWith('GCS ')) {
        _disabilityCtrl.text = gcsSummary;
      } else if (!current.contains('GCS ')) {
        _disabilityCtrl.text = '$current; $gcsSummary';
      }
    });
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

  _LabUnit _classifyLabUnit(String item) {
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

  String _unitTitle(_LabUnit unit) {
    switch (unit) {
      case _LabUnit.poct:
        return 'POCT (Point of Care Testing — ECG, POCUS, Pregnancy Test)';
      case _LabUnit.laboratory:
        return 'Laboratory Unit (Blood, Urine & Microbiology)';
      case _LabUnit.radiology:
        return 'Radiology Unit (X-Ray, CT, Ultrasound)';
      case _LabUnit.respiratory:
        return 'Respiratory Unit (ABG, VBG)';
    }
  }

  void _moveUnit(_LabUnit unit, int delta) {
    final idx = _labUnitOrder.indexOf(unit);
    final next = idx + delta;
    if (idx < 0 || next < 0 || next >= _labUnitOrder.length) return;
    setState(() {
      final item = _labUnitOrder.removeAt(idx);
      _labUnitOrder.insert(next, item);
    });
  }

  void _moveLabItem(_LabUnit unit, int index, int delta) {
    final list = _unitItemOrder[unit]!;
    final next = index + delta;
    if (index < 0 || next < 0 || next >= list.length) return;
    setState(() {
      final item = list.removeAt(index);
      list.insert(next, item);
      _syncDraftLabsOrder();
    });
  }

  void _syncDraftLabsOrder() {
    final orderedAll = <_LabUnit>[
      ..._labUnitOrder,
      for (final u in _LabUnit.values)
        if (!_labUnitOrder.contains(u)) u,
    ].expand((u) => _unitItemOrder[u] ?? const <String>[]).toList();

    final selectedSet = _draft.labsSelected.map((e) => e.toUpperCase()).toSet();
    final nextSelected = <String>[];
    for (final item in orderedAll) {
      if (selectedSet.contains(item.toUpperCase()) &&
          !nextSelected.any((e) => e.toUpperCase() == item.toUpperCase())) {
        nextSelected.add(item);
      }
    }
    for (final item in _draft.labsSelected) {
      if (!nextSelected.any((e) => e.toUpperCase() == item.toUpperCase())) {
        nextSelected.add(item);
      }
    }
    _draft.labsSelected
      ..clear()
      ..addAll(nextSelected);
  }

  String _cleanNumber(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toString();

  String _getMedMetaTag(CustomMedication med, String prefix) {
    final notes = med.notes;
    for (final segment in notes.split('|')) {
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

  String _extractFreeClinicalNotes(CustomMedication med) {
    final parts = <String>[];
    for (final seg in med.notes.split('|')) {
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
          lower.startsWith('instructions:') ||
          lower.startsWith('bag_drug:') ||
          lower.startsWith('bag_vol:') ||
          lower.startsWith('bag_amt:') ||
          lower.startsWith('bag_ml:') ||
          lower.startsWith('bag_diluent:') ||
          lower.startsWith('diluent:') ||
          lower.startsWith('inf_rate:') ||
          lower.startsWith('inf_unit:') ||
          lower.startsWith('inf_max:') ||
          lower.startsWith('inf_max_unit:') ||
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
      if (cleaned.isNotEmpty) parts.add(cleaned);
    }
    return parts.join('; ');
  }

  String _baseMassUnit(String u) {
    final l = u.toLowerCase();
    if (l.startsWith('units')) return 'units';
    if (l.startsWith('mcg')) return 'mcg';
    if (l.startsWith('meq')) return 'mEq';
    if (l.startsWith('g/')) return 'g';
    return 'mg';
  }

  String _formatMedDisplayTitle(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    if (g.isEmpty && b.isEmpty) return 'Medication';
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

  String _formatBankLine(CustomMedication med, {required bool isStatTarget}) {
    final override = _getMedMetaTag(med, 'pdf_override:');
    if (override.isNotEmpty) return override;

    final name = _formatMedDisplayTitle(med);
    final cleanVal = _cleanNumber(med.doseValue);
    final unitTrim = med.doseUnit.trim();
    final unitLower = unitTrim.toLowerCase();
    final baseUnit = _baseMassUnit(unitTrim);

    final routeOverride = _getMedMetaTag(med, 'route_detail:');
    final route =
        routeOverride.isNotEmpty ? routeOverride : _normalizeRoute(med.route);
    final routeLower = med.route.trim().toLowerCase();

    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'mcg/dose' ||
        unitLower == 'units/dose' ||
        unitLower == 'meq/dose';
    final doseSegment = isFlat
        ? '$cleanVal ${unitLower == 'g/dose' ? 'g' : baseUnit}'
        : '$cleanVal $unitTrim';

    final unitCountPart = _formatStrengthAndCount(med, med.doseValue, baseUnit);
    final doseWithCount =
        unitCountPart.isEmpty ? doseSegment : '$doseSegment, $unitCountPart';

    final freq = med.frequency.trim();
    final prnReason = _getMedMetaTag(med, 'prn_reason:');
    final isStatOrder = isStatTarget ||
        med.isEmergency ||
        routeLower.contains('bolus') ||
        freq.toUpperCase().contains('STAT');

    String schedulePart = freq;
    if (prnReason.isNotEmpty) {
      if (freq.toUpperCase().contains('PRN')) {
        schedulePart = '$freq $prnReason';
      } else if (prnReason.toUpperCase().startsWith('PRN')) {
        schedulePart =
            schedulePart.isEmpty ? prnReason : '$schedulePart $prnReason';
      } else {
        final isExplicitPrn =
            med.notes.toLowerCase().contains('prn:true') || schedulePart.isEmpty;
        final indTag = isExplicitPrn ? 'PRN $prnReason' : '($prnReason)';
        schedulePart = schedulePart.isEmpty ? indTag : '$schedulePart $indTag';
      }
    } else if (isStatOrder && !freq.toUpperCase().contains('STAT')) {
      schedulePart = schedulePart.isEmpty ? 'STAT' : '$schedulePart STAT';
    }

    final courseDur = _getMedMetaTag(med, 'course:');
    final infDur = _extractInfusionDuration(med);
    String durationPart = '';
    if (courseDur.isNotEmpty) {
      durationPart = courseDur.toLowerCase().startsWith('x ') ||
              courseDur.toLowerCase().startsWith('for ')
          ? ', $courseDur'
          : ', x $courseDur';
    } else if (routeLower.contains('infusion') &&
        infDur.isNotEmpty &&
        infDur.toLowerCase() != 'continuous') {
      durationPart = ', $infDur';
    }

    final instructions = _getMedMetaTag(med, 'instructions:');
    final holdNote = _getMedMetaTag(med, 'hold:');
    final freeNotes = _extractFreeClinicalNotes(med);
    final tailParts = <String>[
      if (instructions.isNotEmpty) instructions,
      if (freeNotes.isNotEmpty) freeNotes,
      if (holdNote.isNotEmpty) 'hold $holdNote',
    ];
    final tailPart = tailParts.isEmpty ? '' : ' (${tailParts.join('; ')})';

    if (unitLower.endsWith('/min') || unitLower.endsWith('/hr')) {
      final bagDrug = _getMedMetaTag(med, 'bag_drug:');
      final bagVol = _getMedMetaTag(med, 'bag_vol:');
      final diluent = _getMedMetaTag(med, 'diluent:');
      final bagParts = <String>[];
      if (bagDrug.isNotEmpty) bagParts.add(bagDrug);
      if (bagVol.isNotEmpty) bagParts.add('$bagVol mL');
      if (diluent.isNotEmpty) bagParts.add(diluent);
      final bagPart = bagParts.isEmpty ? '' : ' (${bagParts.join(' / ')})';
      return '$name$bagPart: Start at $doseSegment $route${schedulePart.isEmpty ? "" : " $schedulePart"}$durationPart$tailPart'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    return '$name: $doseWithCount $route${schedulePart.isEmpty ? "" : " $schedulePart"}$durationPart$tailPart'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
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

  void _addFromBankToTarget(CustomMedication med, {required bool isStat}) {
    final line = _formatBankLine(med, isStatTarget: isStat);
    setState(() {
      if (isStat) {
        _draft.statMedications.add(line);
        _statSearchCtrl.clear();
        _statSearchFocus.unfocus();
      } else {
        _draft.maintenanceMedications.add(line);
        _maintSearchCtrl.clear();
        _maintSearchFocus.unfocus();
      }
    });
  }

  void _addManualStat() {
    final txt = _statManualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _draft.statMedications.add(txt);
      _statManualCtrl.clear();
    });
  }

  void _addManualMaint() {
    final txt = _maintManualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _draft.maintenanceMedications.add(txt);
      _maintManualCtrl.clear();
    });
  }

  void _addManualIvFluid() {
    final txt = _ivFluidManualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _draft.ivFluids.add(txt);
      _ivFluidManualCtrl.clear();
    });
  }

  void _addCustomLab() {
    final lab = _customLabCtrl.text.trim();
    if (lab.isEmpty) return;
    final unit = _classifyLabUnit(lab);
    setState(() {
      final list = _unitItemOrder[unit]!;
      if (!list.any((e) => e.toUpperCase() == lab.toUpperCase())) {
        list.add(lab);
      }
      if (!_draft.labsSelected.contains(lab)) {
        _draft.labsSelected.add(lab);
      }
      _syncDraftLabsOrder();
      _customLabCtrl.clear();
    });
  }

  void _toggleVitalsOption(String opt, bool selected) {
    final parts = _vitalsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (selected) {
      if (!parts.any((p) => p.toLowerCase() == opt.toLowerCase())) {
        parts.add(opt);
      }
    } else {
      parts.removeWhere((p) => p.toLowerCase() == opt.toLowerCase());
    }
    setState(() => _vitalsCtrl.text = parts.join(', '));
  }

  void _saveAndClose() {
    _syncDraftLabsOrder();
    final updated = _draft.copyWith(
      workingImpression: _impressionCtrl.text.trim(),
      coManagement: _coMgmtCtrl.text.trim(),
      wof: _wofCtrl.text.trim(),
    );
    updated.primarySurvey['airway'] = _airwayCtrl.text.trim();
    updated.primarySurvey['breathing'] = _breathingCtrl.text.trim();
    updated.primarySurvey['circulation'] = _circulationCtrl.text.trim();
    updated.primarySurvey['disability'] = _disabilityCtrl.text.trim();
    updated.primarySurvey['exposure'] = _exposureCtrl.text.trim();

    updated.secondarySurvey['symptoms'] = _symptomsCtrl.text.trim();
    updated.secondarySurvey['allergies'] = _allergiesCtrl.text.trim();
    updated.secondarySurvey['medications'] = _medicationsCtrl.text.trim();
    updated.secondarySurvey['past_history'] = _pastHistoryCtrl.text.trim();
    updated.secondarySurvey['last_meal'] = _lastMealCtrl.text.trim();
    updated.secondarySurvey['events'] = _eventsCtrl.text.trim();
    updated.secondarySurvey['who_primary_checks'] = _whoChecks.join('|');
    updated.secondarySurvey['gcs_e'] = _gcsEye.toString();
    updated.secondarySurvey['gcs_v'] = _gcsVerbal.toString();
    updated.secondarySurvey['gcs_m'] = _gcsMotor.toString();
    updated.secondarySurvey['gcs_qualified'] = _gcsQualified.toString();
    updated.secondarySurvey['head_to_toe_normal_systems'] =
        _normalSystems.join(',');
    updated.secondarySurvey['head_to_toe_abnormal'] =
        _headToToeAbnormalCtrl.text.trim();

    updated.admission['room'] = _roomCtrl.text.trim();
    updated.admission['disposition'] = _dispositionCtrl.text.trim();
    updated.admission['service'] = _serviceCtrl.text.trim();

    updated.nursing['o2_support'] = _o2SupportCtrl.text.trim();
    updated.nursing['vitals'] = _vitalsCtrl.text.trim();
    updated.nursing['diet'] = _dietCtrl.text.trim();
    updated.nursing['activity'] = _activityCtrl.text.trim();

    Navigator.pop(context, updated);
  }

  Widget _buildWhoLetterField(
    String letter,
    String label,
    TextEditingController ctrl,
  ) {
    final options = _whoPrimaryOptions[letter] ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: ctrl,
            decoration: InputDecoration(
              labelText: '$letter — $label',
              isDense: true,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: options.map((opt) {
              final selected = _whoChecks.contains(opt);
              return FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text(opt, style: const TextStyle(fontSize: 11)),
                selected: selected,
                selectedColor: ClinicalColors.normalGreen.withOpacity(0.16),
                onSelected: (_) => _toggleWhoCheck(letter, opt),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildGcsCard() {
    final total = _gcsEye + _gcsVerbal + _gcsMotor;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ClinicalColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'GCS Score: $total/15${_gcsQualified ? " (Qualified*)" : ""}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              FilterChip(
                visualDensity: VisualDensity.compact,
                label: const Text(
                  'Qualified GCS (sedated/intubated/eye-closed)',
                  style: TextStyle(fontSize: 10.5),
                ),
                selected: _gcsQualified,
                onSelected: (v) => _updateGcs(qualified: v),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _gcsEye,
                  isDense: true,
                  decoration:
                      const InputDecoration(labelText: 'Eye (E)', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 4, child: Text('4 - Spont')),
                    DropdownMenuItem(value: 3, child: Text('3 - Voice')),
                    DropdownMenuItem(value: 2, child: Text('2 - Pain')),
                    DropdownMenuItem(value: 1, child: Text('1 - None')),
                  ],
                  onChanged: (v) => _updateGcs(eye: v),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _gcsVerbal,
                  isDense: true,
                  decoration: const InputDecoration(
                      labelText: 'Verbal (V)', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 5, child: Text('5 - Oriented')),
                    DropdownMenuItem(value: 4, child: Text('4 - Confused')),
                    DropdownMenuItem(value: 3, child: Text('3 - Words')),
                    DropdownMenuItem(value: 2, child: Text('2 - Sounds')),
                    DropdownMenuItem(value: 1, child: Text('1 - None')),
                  ],
                  onChanged: (v) => _updateGcs(verbal: v),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _gcsMotor,
                  isDense: true,
                  decoration: const InputDecoration(
                      labelText: 'Motor (M)', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 6, child: Text('6 - Obeys')),
                    DropdownMenuItem(value: 5, child: Text('5 - Localize')),
                    DropdownMenuItem(value: 4, child: Text('4 - Withdraw')),
                    DropdownMenuItem(value: 3, child: Text('3 - Flexion')),
                    DropdownMenuItem(value: 2, child: Text('2 - Extens')),
                    DropdownMenuItem(value: 1, child: Text('1 - None')),
                  ],
                  onChanged: (v) => _updateGcs(motor: v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeadToToeCard() {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ClinicalColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Head-to-Toe Assessment (after SAMPLE)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 2),
          const Text(
            'Tick normal systems only after full exam; document positive/abnormal findings with L/R side.',
            style: TextStyle(fontSize: 11, color: Colors.black54),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: _headToToeSystems.map((entry) {
              final (key, label) = entry;
              final checked = _normalSystems.contains(key);
              return FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text('$label (N)', style: const TextStyle(fontSize: 11)),
                selected: checked,
                selectedColor: ClinicalColors.normalGreen.withOpacity(0.16),
                onSelected: (_) => setState(() {
                  if (checked) {
                    _normalSystems.remove(key);
                  } else {
                    _normalSystems.add(key);
                  }
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _headToToeAbnormalCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Abnormal / Positive Head-to-Toe Findings (L/R)',
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupedLabsCard() {
    final allLabItems = <String>{
      ..._commonLabs,
      ..._draft.labsSelected,
    };

    for (final lab in allLabItems) {
      final unit = _classifyLabUnit(lab);
      final list = _unitItemOrder[unit]!;
      if (!list.any((e) => e.toUpperCase() == lab.toUpperCase())) {
        list.add(lab);
      }
    }

    Widget buildUnitGroup(int position, _LabUnit unit) {
      final unitLabs = _unitItemOrder[unit] ?? const <String>[];
      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ClinicalColors.subtleBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${position + 1}. ${_unitTitle(unit)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: ClinicalColors.inkPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Move section up',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward, size: 16),
                  onPressed: position == 0 ? null : () => _moveUnit(unit, -1),
                ),
                IconButton(
                  tooltip: 'Move section down',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_downward, size: 16),
                  onPressed: position == _labUnitOrder.length - 1
                      ? null
                      : () => _moveUnit(unit, 1),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (!_reorderLabsMode)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: unitLabs.map((lab) {
                  final selected = _draft.labsSelected.contains(lab);
                  return FilterChip(
                    label: Text(
                      lab,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? Colors.white : Colors.black87,
                      ),
                    ),
                    selected: selected,
                    selectedColor: ClinicalColors.normalGreen,
                    checkmarkColor: Colors.white,
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          if (!_draft.labsSelected.contains(lab)) {
                            _draft.labsSelected.add(lab);
                          }
                        } else {
                          _draft.labsSelected.remove(lab);
                        }
                        _syncDraftLabsOrder();
                      });
                    },
                  );
                }).toList(),
              )
            else
              Column(
                children: unitLabs.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final lab = entry.value;
                  final selected = _draft.labsSelected.contains(lab);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: selected
                          ? ClinicalColors.normalGreen.withOpacity(0.10)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: selected
                            ? ClinicalColors.normalGreen
                            : ClinicalColors.subtleBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.drag_indicator,
                          size: 16,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            lab,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Move earlier',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.chevron_left, size: 18),
                          onPressed:
                              idx == 0 ? null : () => _moveLabItem(unit, idx, -1),
                        ),
                        IconButton(
                          tooltip: 'Move later',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.chevron_right, size: 18),
                          onPressed: idx == unitLabs.length - 1
                              ? null
                              : () => _moveLabItem(unit, idx, 1),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      );
    }

    return _BuilderCard(
      title: '4. LABORATORY & IMAGING',
      accent: ClinicalColors.normalGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customLabCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Add Custom Lab / Imaging',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ClinicalColors.normalGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: _addCustomLab,
                child: const Text('+ Add'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _reorderLabsMode = !_reorderLabsMode),
                icon: Icon(
                  _reorderLabsMode ? Icons.check : Icons.swap_vert,
                  size: 16,
                ),
                label: Text(_reorderLabsMode ? 'Done' : 'Reorder'),
              ),
            ],
          ),
          ..._labUnitOrder
              .asMap()
              .entries
              .map((e) => buildUnitGroup(e.key, e.value)),
        ],
      ),
    );
  }

  Widget _buildBankAutocomplete({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hintText,
    required String badgeLabel,
    required Color badgeColor,
    required void Function(CustomMedication) onSelected,
  }) {
    if (_medBank.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: ClinicalColors.emergencyRed.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Medication Bank is empty. Add drugs in Med Bank & Drip.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: _loadMedBank,
            ),
          ],
        ),
      );
    }

    return RawAutocomplete<CustomMedication>(
      textEditingController: controller,
      focusNode: focusNode,
      displayStringForOption: _formatMedDisplayTitle,
      optionsBuilder: (val) {
        final q = val.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<CustomMedication>.empty();
        return _medBank.where((m) =>
            m.genericName.toLowerCase().contains(q) ||
            m.brandName.toLowerCase().contains(q) ||
            m.route.toLowerCase().contains(q));
      },
      onSelected: onSelected,
      fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
        controller: ctrl,
        focusNode: focus,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: '$hintText (${_medBank.length} loaded)...',
          prefixIcon: const Icon(Icons.search, size: 19),
          suffixIcon: ctrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    ctrl.clear();
                    setState(() {});
                  },
                )
              : null,
          isDense: true,
        ),
      ),
      optionsViewBuilder: (ctx, onSelectOption, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, maxWidth: 520),
            child: ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: options.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final med = options.elementAt(i);
                return ListTile(
                  dense: true,
                  title: Text(
                    _formatMedDisplayTitle(med),
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  subtitle: Text(
                    _formatMedSubtitle(med),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                  onTap: () => onSelectOption(med),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMedicationSubBlock({
    required String title,
    required Color accent,
    required List<String> items,
    required TextEditingController searchCtrl,
    required FocusNode searchFocus,
    required String searchHint,
    required String badgeLabel,
    required void Function(CustomMedication) onSelectFromBank,
    required TextEditingController manualCtrl,
    required String manualHint,
    required VoidCallback onAddManual,
    required void Function(int) onRemoveAt,
    void Function(int index, String newLine)? onEditAt,
    String editTitle = 'Edit Order Line',
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ClinicalColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              color: accent,
            ),
          ),
          const SizedBox(height: 8),
          _buildBankAutocomplete(
            controller: searchCtrl,
            focusNode: searchFocus,
            hintText: searchHint,
            badgeLabel: badgeLabel,
            badgeColor: accent,
            onSelected: onSelectFromBank,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: manualCtrl,
                  decoration: InputDecoration(
                    hintText: manualHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: onAddManual,
                child: const Text('+ Add'),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...items.asMap().entries.map(
                  (e) => Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('• ${e.value}'),
                        ),
                      ),
                      if (onEditAt != null)
                        IconButton(
                          tooltip: 'Edit order line',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          onPressed: () => _editOrderLineDialog(
                            title: editTitle,
                            initialValue: e.value,
                            onSave: (nextLine) =>
                                setState(() => onEditAt(e.key, nextLine)),
                          ),
                        ),
                      IconButton(
                        tooltip: 'Remove order line',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 15),
                        onPressed: () => onRemoveAt(e.key),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentVitalsLower = _vitalsCtrl.text.toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit ABCDE & Full Orders'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ClinicalColors.normalGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: _saveAndClose,
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Apply Orders'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _BuilderCard(
            title: '1. DIAGNOSIS & DISPOSITION',
            accent: ClinicalColors.emergencyRed,
            child: Column(
              children: [
                TextField(
                  controller: _impressionCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Working Impression / Diagnosis',
                      isDense: true),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dispositionCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Disposition', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _roomCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Room / Unit', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _serviceCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Service / Admitting MD', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _coMgmtCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Co-Management', isDense: true),
                ),
              ],
            ),
          ),
          _BuilderCard(
            title: '2. PRIMARY & SECONDARY SURVEY (WHO ABCDE + SAMPLE & HEAD-TO-TOE)',
            accent: ClinicalColors.inkPrimary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildWhoLetterField('A', 'Airway', _airwayCtrl),
                _buildWhoLetterField('B', 'Breathing', _breathingCtrl),
                _buildWhoLetterField('C', 'Circulation', _circulationCtrl),
                _buildWhoLetterField('D', 'Disability', _disabilityCtrl),
                _buildGcsCard(),
                _buildWhoLetterField('E', 'Exposure', _exposureCtrl),
                const Divider(height: 16),
                TextField(
                  controller: _symptomsCtrl,
                  decoration: const InputDecoration(
                      labelText: 'S — Symptoms', isDense: true),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _allergiesCtrl,
                        decoration: const InputDecoration(
                            labelText: 'A — Allergies', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _lastMealCtrl,
                        decoration: const InputDecoration(
                            labelText: 'L — Last Meal', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _medicationsCtrl,
                  decoration: const InputDecoration(
                      labelText: 'M — Home Medications', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _pastHistoryCtrl,
                  decoration: const InputDecoration(
                      labelText: 'P — Past Medical History', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _eventsCtrl,
                  decoration: const InputDecoration(
                      labelText: 'E — Events Leading to Presentation',
                      isDense: true),
                ),
                _buildHeadToToeCard(),
              ],
            ),
          ),
          _BuilderCard(
            title: '3. O2 SUPPORT, MONITORING, DIET & ACTIVITY',
            accent: ClinicalColors.normalGreen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('O2 Support',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _o2Options
                      .map((opt) => FilterChip(
                            label: Text(opt,
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _o2SupportCtrl.text.trim() == opt,
                            onSelected: (_) =>
                                setState(() => _o2SupportCtrl.text = opt),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _o2SupportCtrl,
                  decoration: const InputDecoration(isDense: true),
                ),
                const Divider(height: 16),
                const Text('Vitals & I&O Monitoring',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _vitalsOptions
                      .map((opt) => FilterChip(
                            label: Text(opt,
                                style: const TextStyle(fontSize: 11.5)),
                            selected:
                                currentVitalsLower.contains(opt.toLowerCase()),
                            onSelected: (v) => _toggleVitalsOption(opt, v),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _vitalsCtrl,
                  decoration: const InputDecoration(isDense: true),
                ),
                const Divider(height: 16),
                const Text('Diet',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _dietOptions
                      .map((opt) => FilterChip(
                            label: Text(opt,
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _dietCtrl.text.trim() == opt,
                            onSelected: (_) =>
                                setState(() => _dietCtrl.text = opt),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _dietCtrl,
                  decoration: const InputDecoration(isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _activityCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Activity / Positioning', isDense: true),
                ),
              ],
            ),
          ),
          _buildGroupedLabsCard(),
          _BuilderCard(
            title: '5. MEDICATIONS & IV FLUIDS',
            accent: ClinicalColors.emergencyRed,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMedicationSubBlock(
                  title: 'STAT Medications',
                  accent: ClinicalColors.emergencyRed,
                  items: _draft.statMedications,
                  searchCtrl: _statSearchCtrl,
                  searchFocus: _statSearchFocus,
                  searchHint: 'Search Medication Bank for STAT Meds',
                  badgeLabel: '+ STAT',
                  onSelectFromBank: (med) =>
                      _addFromBankToTarget(med, isStat: true),
                  manualCtrl: _statManualCtrl,
                  manualHint: 'Manual STAT Medication Order Line...',
                  onAddManual: _addManualStat,
                  editTitle: 'Edit STAT Medication SIG',
                  onEditAt: (idx, nextLine) =>
                      _draft.statMedications[idx] = nextLine,
                  onRemoveAt: (idx) =>
                      setState(() => _draft.statMedications.removeAt(idx)),
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ClinicalColors.subtleBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'IV Fluids',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: ClinicalColors.normalGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ivFluidManualCtrl,
                              decoration: const InputDecoration(
                                hintText:
                                    'Add IV Fluid (e.g. Line 1: 1L PNSS to run at 60 cc/hr)...',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: ClinicalColors.normalGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _addManualIvFluid,
                            child: const Text('+ Add'),
                          ),
                        ],
                      ),
                      if (_draft.ivFluids.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ..._draft.ivFluids.asMap().entries.map(
                              (e) => Row(
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text('• ${e.value}'),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit IV fluid line',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 15),
                                    onPressed: () => _editOrderLineDialog(
                                      title: 'Edit IV Fluid Line',
                                      initialValue: e.value,
                                      onSave: (nextLine) => setState(
                                          () => _draft.ivFluids[e.key] = nextLine),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close, size: 15),
                                    onPressed: () => setState(
                                        () => _draft.ivFluids.removeAt(e.key)),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
                _buildMedicationSubBlock(
                  title: 'Maintenance / PRN Medications',
                  accent: ClinicalColors.normalGreen,
                  items: _draft.maintenanceMedications,
                  searchCtrl: _maintSearchCtrl,
                  searchFocus: _maintSearchFocus,
                  searchHint:
                      'Search Medication Bank for Maintenance / PRN Meds',
                  badgeLabel: '+ Maint',
                  onSelectFromBank: (med) =>
                      _addFromBankToTarget(med, isStat: false),
                  manualCtrl: _maintManualCtrl,
                  manualHint: 'Manual Maintenance / PRN Order Line...',
                  onAddManual: _addManualMaint,
                  editTitle: 'Edit Maintenance / PRN Medication SIG',
                  onEditAt: (idx, nextLine) =>
                      _draft.maintenanceMedications[idx] = nextLine,
                  onRemoveAt: (idx) => setState(
                      () => _draft.maintenanceMedications.removeAt(idx)),
                ),
              ],
            ),
          ),
          _BuilderCard(
            title: '6. SPECIAL ORDERS & WATCH OUT FOR (WOF)',
            accent: ClinicalColors.inkPrimary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _specialOrderCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Add Special Order...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        final t = _specialOrderCtrl.text.trim();
                        if (t.isEmpty) return;
                        setState(() {
                          _draft.specialOrders.add(t);
                          _specialOrderCtrl.clear();
                        });
                      },
                      child: const Text('+ Add'),
                    ),
                  ],
                ),
                if (_draft.specialOrders.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._draft.specialOrders.asMap().entries.map(
                        (e) => Row(
                          children: [
                            Expanded(child: Text('• ${e.value}')),
                            IconButton(
                              tooltip: 'Edit special order',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              onPressed: () => _editOrderLineDialog(
                                title: 'Edit Special Order',
                                initialValue: e.value,
                                onSave: (nextLine) => setState(
                                    () => _draft.specialOrders[e.key] = nextLine),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 15),
                              onPressed: () => setState(
                                  () => _draft.specialOrders.removeAt(e.key)),
                            ),
                          ],
                        ),
                      ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: _wofCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Watch Out For (WOF)',
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuilderCard extends StatelessWidget {
  final String title;
  final Color accent;
  final Widget child;

  const _BuilderCard({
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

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

  final List<String> _dispositionOptions = [
    'Admit',
    'Transfer',
    'Discharge',
    'HAMA',
  ];

  final List<String> _refusalOptions = [
    'HAMA',
    'DNR',
    'DNI',
    'Treatment Refusal',
  ];

  final List<String> _individualRedSigns = [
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

  final List<String> _quickO2Checkboxes = [
    'Room Air (NC if SpO2 < 94%)',
    'O2 via Nasal Cannula 2-4 LPM',
    'O2 via Face Mask 6-10 LPM',
    'O2 via NRBM 10-15 LPM',
    'CPAP',
    'BiPAP',
    'Mechanical Ventilator',
    'Intubation',
  ];

  final List<String> _quickMonitoringCheckboxes = [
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

  bool get _isFemaleFromAgeSex {
    final lower = _ageSexCtrl.text.trim().toLowerCase();
    return RegExp(r'(?:^|[\s/,])f(?:emale)?(?:$|[\s/,])').hasMatch(lower);
  }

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
    if (neuro.contains('comatose') ||
        neuro.contains('unresponsive') ||
        neuro.contains('gcs 3')) {
      return true;
    }
    return false;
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
    final female = isFemale ?? _isFemaleFromAgeSex;
    final base = female ? 45.5 : 50.0;
    final ibw = base + 0.91 * (h - 152.4);
    return ibw > 0 ? ibw : null;
  }

  int _computeTargetVtMl({
    double? heightCm,
    bool? isFemale,
    double mlPerKg = 7.0,
  }) {
    final ibw = _computeIdealBodyWeightKg(
      heightCm: heightCm,
      isFemale: isFemale,
    );
    final refWeight = ibw ?? _weightKg ?? 60.0;
    return (refWeight * mlPerKg).round();
  }

  void _recalculateVentVtFromHeight() {
    if (_ventMode == 'AC/PC' || _ventMode == 'PSV') return;
    final vt = _computeTargetVtMl(mlPerKg: _ventMlPerKg);
    _ventTvPinspCtrl.text = '$vt mL';
    final currentO2 = widget.orderSet?.nursing['o2_support'] ?? '';
    if (currentO2.toLowerCase().startsWith('mechanical ventilator')) {
      _syncRespiratorySettings('Mechanical Ventilator');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final nowStr = DateFormat('MM/dd/yyyy HH:mm').format(DateTime.now());
    final timeOnlyStr = DateFormat('HH:mm').format(DateTime.now());
    _dateTimeCtrl = TextEditingController(text: nowStr);
    _informedDrCtrl =
        TextEditingController(text: widget.orderSet?.attendingInformedName ?? '');
    _informedTimeCtrl = TextEditingController(
        text: (widget.orderSet?.attendingInformedTime ?? '').isEmpty
            ? timeOnlyStr
            : widget.orderSet!.attendingInformedTime);
    _reassessmentCtrl.text = widget.orderSet?.reassessmentNote ?? '';
    _coMgmtCtrl.text = widget.orderSet?.coManagement ?? '';
    _loadPhysicianProfile();
    _loadMedBank();
    _syncFromSavedPatientIfAny();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _facilityCtrl.dispose();
    _nameCtrl.dispose();
    _ageSexCtrl.dispose();
    _roomCtrl.dispose();
    _dispositionCtrl.dispose();
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    _egfrCtrl.dispose();
    _dateTimeCtrl.dispose();
    _doctorNameCtrl.dispose();
    _licenseCtrl.dispose();
    _admittingDrCtrl.dispose();
    _prevLabsCtrl.dispose();
    _refusalNoteCtrl.dispose();
    _customLabCtrl.dispose();
    _customRedSignCtrl.dispose();
    _coMgmtCtrl.dispose();
    _specialOrderFreeCtrl.dispose();
    _medSearchCtrl.dispose();
    _medSearchFocus.dispose();
    _reassessmentCtrl.dispose();
    _informedDrCtrl.dispose();
    _informedTimeCtrl.dispose();
    _cpapPeepCtrl.dispose();
    _cpapFio2Ctrl.dispose();
    _bipapIpapCtrl.dispose();
    _bipapEpapCtrl.dispose();
    _bipapFio2Ctrl.dispose();
    _bipapRateCtrl.dispose();
    _ventTvPinspCtrl.dispose();
    _ventRrCtrl.dispose();
    _ventPeepCtrl.dispose();
    _ventFio2Ctrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadMedBank();
    }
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
        widget.orderSet?.id != oldWidget.orderSet?.id) {
      _syncFromSavedPatientIfAny();
    }
  }

  String _cleanNumber(double value) {
    return value % 1 == 0 ? value.toInt().toString() : value.toString();
  }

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
    final isInfusion = med.route.toLowerCase().contains('infusion');
    final durationPart =
        isInfusion ? ' • ${_extractInfusionDuration(med)}' : '';
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' • ${med.frequency.trim()}';
    return '$doseText • ${med.route}$durationPart$freqPart';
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

  Future<void> _loadMedBank() async {
    final bank = await LocalDbService.getMedications();
    if (!mounted) return;

    final seen = <String>{};
    final deduplicated = <CustomMedication>[];
    for (final m in bank) {
      final key =
          '${m.genericName.trim().toLowerCase()}|${m.brandName.trim().toLowerCase()}|${m.doseValue}|${m.doseUnit.trim().toLowerCase()}|${m.route.trim().toLowerCase()}|${m.frequency.trim().toLowerCase()}';
      if (seen.add(key)) {
        deduplicated.add(m);
      }
    }

    setState(() => _medBank = deduplicated);
  }

  bool _isRsiLine(String line) {
    final upper = line.trim().toUpperCase();
    return upper.startsWith('RSI:') ||
        upper.startsWith('RSI PRE-TREATMENT:') ||
        upper.startsWith('RSI INDUCTION:') ||
        upper.startsWith('RSI PARALYTIC:');
  }

  bool _isPostIntubationLine(String line) {
    final upper = line.trim().toUpperCase();
    return upper.startsWith('POST-INTUB:') ||
        upper.startsWith('POST-INTUBATION') ||
        upper.startsWith('PRE-INTUBATION:') ||
        upper.startsWith('ETT PLACEMENT:') ||
        upper.startsWith('VENT & AIRWAY CARE:') ||
        upper.startsWith('STRESS ULCER PROPHYLAXIS:');
  }

  String _stripOrderTag(String line) {
    return line
        .replaceFirst(RegExp(r'^RSI:\s*', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^POST-INTUB:\s*', caseSensitive: false), '')
        .trim();
  }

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
      final orderRoom = (o?.admission['room'] ?? '').trim();
      if (orderRoom.isNotEmpty) {
        _roomCtrl.text = orderRoom;
      }
      final orderService = (o?.admission['service'] ?? '').trim();
      if (orderService.isNotEmpty && !orderService.contains('______')) {
        _admittingDrCtrl.text = orderService;
      }
    }

    final savedHeight = (o?.admission['height_cm'] ?? '').trim();
    if (savedHeight.isNotEmpty) {
      _heightCtrl.text = savedHeight;
    }

    final orderDisp = (o?.admission['disposition'] ?? '').trim();
    if (_dispositionOptions.contains(orderDisp)) {
      _dispositionCtrl.text = orderDisp;
    } else if (orderDisp.isNotEmpty && !orderDisp.contains('/')) {
      _dispositionCtrl.text = orderDisp;
    } else {
      _dispositionCtrl.text = 'Admit';
    }

    _prevLabsCtrl.text = (o?.secondarySurvey['previous_labs'] ?? '').trim();

    _selectedRefusalTypes.clear();
    final savedRefusalTypes = (o?.secondarySurvey['refusal_types'] ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty);
    _selectedRefusalTypes.addAll(savedRefusalTypes);
    if (_dispositionCtrl.text.trim().toUpperCase() == 'HAMA' &&
        !_selectedRefusalTypes.contains('HAMA')) {
      _selectedRefusalTypes.add('HAMA');
    }

    final savedRefusalNote = (o?.secondarySurvey['refusal_note'] ?? '').trim();
    _isComatoseOrMinor =
        savedRefusalNote.contains('family/relatives') || _detectMinorOrComatose();
    if (savedRefusalNote.isNotEmpty) {
      _refusalNoteCtrl.text = savedRefusalNote;
    } else if (_selectedRefusalTypes.isNotEmpty) {
      _refusalNoteCtrl.text = _buildRefusalStatement();
    } else {
      _refusalNoteCtrl.clear();
    }

    final hasRsi = (o?.statMedications ?? []).any(_isRsiLine);
    final hasPostIntub = (o?.maintenanceMedications ?? [])
            .any(_isPostIntubationLine) ||
        (o?.specialOrders ?? []).any(_isPostIntubationLine);
    _forIntubation = hasRsi || hasPostIntub;

    _informedDrCtrl.text = o?.attendingInformedName ?? '';
    _informedTimeCtrl.text = (o?.attendingInformedTime ?? '').isEmpty
        ? DateFormat('HH:mm').format(DateTime.now())
        : o!.attendingInformedTime;
    _reassessmentCtrl.text = o?.reassessmentNote ?? '';
    _coMgmtCtrl.text = o?.coManagement ?? '';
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
      final generated = _buildRefusalStatement();
      _refusalNoteCtrl.text = generated;
      updated.secondarySurvey['refusal_types'] =
          _selectedRefusalTypes.join(',');
      updated.secondarySurvey['refusal_note'] = generated;
    }

    widget.onOrderUpdated(updated);
  }

  Future<void> _loadPhysicianProfile() async {
    final prof = await LocalDbService.getPhysicianProfile();
    if (!mounted) return;
    if (widget.savedPatientOrder == null) {
      setState(() {
        _doctorNameCtrl.text =
            prof['doctor_name'] ?? 'FREOMEL RYAN E. JANUTO, MD';
        _licenseCtrl.text = prof['license_no'] ?? '145966';
        if (_admittingDrCtrl.text.trim().isEmpty) {
          _admittingDrCtrl.text = prof['attending_em'] ?? '';
        }
      });
    }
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
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null || !mounted) return;
    final combined =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      _dateTimeCtrl.text = DateFormat('MM/dd/yyyy HH:mm').format(combined);
    });
  }

  Future<void> _saveChartPerPatientName() async {
    if (widget.orderSet == null) return;
    await _savePhysicianProfile();
    final pName = _nameCtrl.text.trim();
    if (pName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Patient Name before saving the chart.'),
          backgroundColor: ClinicalColors.emergencyRed,
        ),
      );
      return;
    }

    final syncedOrder = widget.orderSet!.copyWith();
    syncedOrder.admission['room'] = _roomCtrl.text.trim();
    syncedOrder.admission['disposition'] = _dispositionCtrl.text.trim();
    syncedOrder.secondarySurvey['previous_labs'] = _prevLabsCtrl.text.trim();
    syncedOrder.secondarySurvey['refusal_types'] =
        _selectedRefusalTypes.join(',');
    syncedOrder.secondarySurvey['refusal_note'] = _refusalNoteCtrl.text.trim();
    if (_heightCtrl.text.trim().isNotEmpty) {
      syncedOrder.admission['height_cm'] = _heightCtrl.text.trim();
    }
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      syncedOrder.admission['service'] = _admittingDrCtrl.text.trim();
    }

    _currentSavedPatientId ??= const Uuid().v4();
    final record = SavedPatientOrder(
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
      orderSet: syncedOrder,
      savedAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    await LocalDbService.savePatientOrder(record);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saved Doctors Order for $pName'),
        backgroundColor: ClinicalColors.normalGreen,
      ),
    );
  }

  void _toggleRedSign(String sign, bool checked) {
    if (widget.orderSet == null) return;
    final list = List<String>.from(widget.orderSet!.highRiskRedSigns);
    if (checked) {
      if (!list.contains(sign)) list.add(sign);
    } else {
      list.remove(sign);
    }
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
    final current = updated.nursing['vitals'] ?? '';
    final parts = current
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

  String _composeCpapOrder() {
    final peep =
        _cpapPeepCtrl.text.trim().isEmpty ? '5' : _cpapPeepCtrl.text.trim();
    final fio2 =
        _cpapFio2Ctrl.text.trim().isEmpty ? '40' : _cpapFio2Ctrl.text.trim();
    return 'CPAP (PEEP $peep cmH2O, FiO2 $fio2%)';
  }

  String _composeBipapOrder() {
    final ipap =
        _bipapIpapCtrl.text.trim().isEmpty ? '12' : _bipapIpapCtrl.text.trim();
    final epap =
        _bipapEpapCtrl.text.trim().isEmpty ? '5' : _bipapEpapCtrl.text.trim();
    final fio2 =
        _bipapFio2Ctrl.text.trim().isEmpty ? '50' : _bipapFio2Ctrl.text.trim();
    final rate = _bipapRateCtrl.text.trim();
    final rateStr = rate.isEmpty ? '' : ', Backup RR $rate bpm';
    return 'BiPAP (IPAP $ipap / EPAP $epap cmH2O, FiO2 $fio2%$rateStr)';
  }

  String _composeMechVentOrder() {
    final ibw = _computeIdealBodyWeightKg();
    final ibwTag = ibw != null
        ? ' [IBW ${ibw.toStringAsFixed(1)} kg @ ${_cleanNumber(_ventMlPerKg)} mL/kg]'
        : '';
    final tvOrP = _ventTvPinspCtrl.text.trim().isEmpty
        ? '${_computeTargetVtMl(mlPerKg: _ventMlPerKg)} mL'
        : _ventTvPinspCtrl.text.trim();
    final rr = _ventRrCtrl.text.trim().isEmpty ? '14' : _ventRrCtrl.text.trim();
    final peep =
        _ventPeepCtrl.text.trim().isEmpty ? '5' : _ventPeepCtrl.text.trim();
    final fio2 =
        _ventFio2Ctrl.text.trim().isEmpty ? '50' : _ventFio2Ctrl.text.trim();
    return 'Mechanical Ventilator ($_ventMode, TV/Pinsp $tvOrP$ibwTag, RR $rr bpm, PEEP $peep cmH2O, FiO2 $fio2%)';
  }

  void _selectO2Checkbox(String item) {
    if (widget.orderSet == null) return;
    if (item == 'Intubation') {
      _openIntubationProtocolDialog();
      return;
    }

    final updated = widget.orderSet!.copyWith();
    if (item == 'CPAP') {
      _forIntubation = false;
      updated.nursing['o2_support'] = _composeCpapOrder();
    } else if (item == 'BiPAP') {
      _forIntubation = false;
      updated.nursing['o2_support'] = _composeBipapOrder();
    } else if (item == 'Mechanical Ventilator') {
      _forIntubation = false;
      _recalculateVentVtFromHeight();
      updated.nursing['o2_support'] = _composeMechVentOrder();
    } else {
      _forIntubation = false;
      updated.nursing['o2_support'] = item;
    }
    widget.onOrderUpdated(updated);
  }

  void _syncRespiratorySettings(String modeType) {
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    if (modeType == 'CPAP') {
      updated.nursing['o2_support'] = _composeCpapOrder();
    } else if (modeType == 'BiPAP') {
      updated.nursing['o2_support'] = _composeBipapOrder();
    } else if (modeType == 'Mechanical Ventilator') {
      updated.nursing['o2_support'] = _composeMechVentOrder();
    }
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
      final base = modalIsFemale ? 45.5 : 50.0;
      final ibw = base + 0.91 * (h - 152.4);
      return ibw > 0 ? ibw : null;
    }

    int calcModalVt() {
      final ibw = calcModalIbw();
      final actualWt = double.tryParse(modalWeightCtrl.text.trim());
      final refWt = ibw ?? actualWt ?? 60.0;
      return (refWt * modalMlPerKg).round();
    }

    final intubVtCtrl = TextEditingController(text: calcModalVt().toString());
    String intubVentMode = 'AC/VC';
    final intubRrCtrl = TextEditingController(text: '14');
    final intubFio2Ctrl = TextEditingController(text: '100');
    final intubPeepCtrl = TextEditingController(text: '5');

    final ettSizeCtrl = TextEditingController(text: '7.5');
    final ettDepthCtrl = TextEditingController(text: '21');
    String tubeChoice = 'NGT';

    final List<_RsiDrugOption> rsiOptions = [
      const _RsiDrugOption(
        id: 'pretreat_fentanyl',
        phase: 'Pre-Treatment',
        chipLabel: '+ Fentanyl (3 mcg/kg)',
        drugName: 'Fentanyl',
        mkDose: 3.0,
        doseUnit: 'mcg/kg',
        concPerMl: 50.0,
        concUnit: 'mcg/mL',
        route: 'SIVP',
      ),
      const _RsiDrugOption(
        id: 'pretreat_lidocaine',
        phase: 'Pre-Treatment',
        chipLabel: '+ Lidocaine (1.5 mg/kg)',
        drugName: 'Lidocaine',
        mkDose: 1.5,
        doseUnit: 'mg/kg',
        concPerMl: 20.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
      const _RsiDrugOption(
        id: 'ind_ketamine_std',
        phase: 'Induction',
        chipLabel: '+ Ketamine (1.5 mg/kg)',
        drugName: 'Ketamine',
        mkDose: 1.5,
        doseUnit: 'mg/kg',
        concPerMl: 50.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
      const _RsiDrugOption(
        id: 'ind_ketamine_low',
        phase: 'Induction',
        chipLabel: '+ Ketamine Low-Dose (0.75 mg/kg)',
        drugName: 'Ketamine',
        mkDose: 0.75,
        doseUnit: 'mg/kg',
        concPerMl: 50.0,
        concUnit: 'mg/mL',
        route: 'IV',
        clinicalNote: 'ICP / high BP dose',
      ),
      const _RsiDrugOption(
        id: 'ind_propofol_std',
        phase: 'Induction',
        chipLabel: '+ Propofol (1 mg/kg)',
        drugName: 'Propofol',
        mkDose: 1.0,
        doseUnit: 'mg/kg',
        concPerMl: 10.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
      const _RsiDrugOption(
        id: 'ind_propofol_low',
        phase: 'Induction',
        chipLabel: '+ Propofol Reduced (0.2 mg/kg)',
        drugName: 'Propofol',
        mkDose: 0.2,
        doseUnit: 'mg/kg',
        concPerMl: 10.0,
        concUnit: 'mg/mL',
        route: 'IV',
        clinicalNote: 'Hemodynamically unstable dose',
      ),
      const _RsiDrugOption(
        id: 'ind_etomidate',
        phase: 'Induction',
        chipLabel: '+ Etomidate (0.3 mg/kg)',
        drugName: 'Etomidate',
        mkDose: 0.3,
        doseUnit: 'mg/kg',
        concPerMl: 2.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
      const _RsiDrugOption(
        id: 'ind_midazolam',
        phase: 'Induction',
        chipLabel: '+ Midazolam (0.05 mg/kg)',
        drugName: 'Midazolam',
        mkDose: 0.05,
        doseUnit: 'mg/kg',
        concPerMl: 5.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
      const _RsiDrugOption(
        id: 'ind_diazepam',
        phase: 'Induction',
        chipLabel: '+ Diazepam (0.2 mg/kg)',
        drugName: 'Diazepam',
        mkDose: 0.2,
        doseUnit: 'mg/kg',
        concPerMl: 5.0,
        concUnit: 'mg/mL',
        route: 'IV',
        maxDoseCap: 20.0,
      ),
      const _RsiDrugOption(
        id: 'para_rocuronium_std',
        phase: 'Paralytic',
        chipLabel: '+ Rocuronium (1 mg/kg)',
        drugName: 'Rocuronium',
        mkDose: 1.0,
        doseUnit: 'mg/kg',
        concPerMl: 10.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
      const _RsiDrugOption(
        id: 'para_rocuronium_shock',
        phase: 'Paralytic',
        chipLabel: '+ Rocuronium Shock (1.6 mg/kg)',
        drugName: 'Rocuronium',
        mkDose: 1.6,
        doseUnit: 'mg/kg',
        concPerMl: 10.0,
        concUnit: 'mg/mL',
        route: 'IV',
        clinicalNote: 'Hypotensive / rapid onset dose',
      ),
      const _RsiDrugOption(
        id: 'para_succinylcholine_std',
        phase: 'Paralytic',
        chipLabel: '+ Succinylcholine (1.5 mg/kg)',
        drugName: 'Succinylcholine',
        mkDose: 1.5,
        doseUnit: 'mg/kg',
        concPerMl: 100.0,
        concUnit: 'mg/mL',
        route: 'IV',
        clinicalNote: 'Avoid if suspected hyperkalemia / renal failure',
      ),
      const _RsiDrugOption(
        id: 'para_succinylcholine_shock',
        phase: 'Paralytic',
        chipLabel: '+ Succinylcholine Shock (2 mg/kg)',
        drugName: 'Succinylcholine',
        mkDose: 2.0,
        doseUnit: 'mg/kg',
        concPerMl: 100.0,
        concUnit: 'mg/mL',
        route: 'IV',
        clinicalNote: 'Hypotensive dose; avoid if hyperkalemia / renal failure',
      ),
      const _RsiDrugOption(
        id: 'para_vecuronium',
        phase: 'Paralytic',
        chipLabel: '+ Vecuronium (0.1 mg/kg)',
        drugName: 'Vecuronium',
        mkDose: 0.1,
        doseUnit: 'mg/kg',
        concPerMl: 1.0,
        concUnit: 'mg/mL',
        route: 'IV',
      ),
    ];

    final List<_SelectedRsiEntry> selectedRsiEntries = [];
    final List<CustomMedication> selectedPostIntubMeds = [];

    String formatRsiEntryLine(_SelectedRsiEntry entry, double weightKg) {
      double rawTotal = entry.option.mkDose * weightKg;
      if (entry.option.maxDoseCap != null &&
          rawTotal > entry.option.maxDoseCap!) {
        rawTotal = entry.option.maxDoseCap!;
      }
      final doseUnitShort =
          entry.option.doseUnit.startsWith('mcg') ? 'mcg' : 'mg';
      final totalStr = _cleanNumber(double.parse(rawTotal.toStringAsFixed(1)));
      final volMl = entry.option.concPerMl > 0
          ? (rawTotal / entry.option.concPerMl).toStringAsFixed(1)
          : '';
      final volSegment = volMl.isNotEmpty
          ? ' [$volMl mL of ${_cleanNumber(entry.option.concPerMl)} ${entry.option.concUnit}]'
          : '';
      final noteSegment = entry.option.clinicalNote != null
          ? ' (${entry.option.clinicalNote})'
          : '';

      return 'RSI: [${entry.option.phase}] ${entry.option.drugName} $totalStr $doseUnitShort (${_cleanNumber(entry.option.mkDose)} ${entry.option.doseUnit}) ${entry.option.route}$volSegment$noteSegment';
    }

    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final ibw = calcModalIbw();
          final actualWt =
              double.tryParse(modalWeightCtrl.text.trim()) ?? 60.0;

          void refreshVt() {
            intubVtCtrl.text = calcModalVt().toString();
          }

          Widget buildRsiChipRow(String phaseTitle, String phaseKey) {
            final items =
                rsiOptions.where((o) => o.phase == phaseKey).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phaseTitle,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 11.5),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: items.map((opt) {
                    final isSelected = selectedRsiEntries
                        .any((e) => e.option.id == opt.id);
                    return OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: isSelected
                            ? ClinicalColors.emergencyRed.withOpacity(0.12)
                            : Colors.white,
                        foregroundColor: isSelected
                            ? ClinicalColors.emergencyRed
                            : Colors.black87,
                        side: BorderSide(
                          color: isSelected
                              ? ClinicalColors.emergencyRed
                              : Colors.black87,
                          width: isSelected ? 1.4 : 1.0,
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        setDialogState(() {
                          if (isSelected) {
                            selectedRsiEntries
                                .removeWhere((e) => e.option.id == opt.id);
                          } else {
                            if (phaseKey == 'Paralytic') {
                              selectedRsiEntries.removeWhere(
                                  (e) => e.option.phase == 'Paralytic');
                            }
                            selectedRsiEntries
                                .add(_SelectedRsiEntry(option: opt));
                          }
                        });
                      },
                      child: Text(
                        opt.chipLabel,
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    );
                  }).toList(),
                ),
              ],
            );
          }

          return AlertDialog(
            title: const Text(
              'Intubation Orders (Separated RSI Medications & Post-Intubation Care)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            content: SizedBox(
              width: 680,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ClinicalColors.normalGreen.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: ClinicalColors.normalGreen.withOpacity(0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PATIENT WEIGHT & HEIGHT (AUTO-COMPUTES RSI DOSE & IBW Vt)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                              color: ClinicalColors.normalGreen,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: modalWeightCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) =>
                                      setDialogState(() => refreshVt()),
                                  decoration: const InputDecoration(
                                    labelText: 'Actual Weight (kg) — RSI Dose',
                                    hintText: 'e.g., 60',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: modalHeightCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) =>
                                      setDialogState(() => refreshVt()),
                                  decoration: const InputDecoration(
                                    labelText: 'Height (cm) — IBW Vt',
                                    hintText: 'e.g., 165',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Male',
                                    style: TextStyle(fontSize: 11.5)),
                                selected: !modalIsFemale,
                                onSelected: (_) => setDialogState(() {
                                  modalIsFemale = false;
                                  refreshVt();
                                }),
                              ),
                              const SizedBox(width: 4),
                              ChoiceChip(
                                label: const Text('Female',
                                    style: TextStyle(fontSize: 11.5)),
                                selected: modalIsFemale,
                                onSelected: (_) => setDialogState(() {
                                  modalIsFemale = true;
                                  refreshVt();
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ibw != null
                                ? 'Weight: ${_cleanNumber(actualWt)} kg (RSI)  •  IBW: ${ibw.toStringAsFixed(1)} kg  •  Target Vt (${_cleanNumber(modalMlPerKg)} mL/kg IBW) = ${calcModalVt()} mL'
                                : 'Weight: ${_cleanNumber(actualWt)} kg (RSI)  •  Enter Height (cm) for Ideal Body Weight Vt (6-8 mL/kg IBW)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: ibw != null
                                  ? ClinicalColors.normalGreen
                                  : ClinicalColors.emergencyRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'PART A — RAPID SEQUENCE INTUBATION (RSI) MEDICATIONS',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: ClinicalColors.emergencyRed),
                    ),
                    const SizedBox(height: 6),
                    buildRsiChipRow('1. Pre-Treatment Agents:', 'Pre-Treatment'),
                    const SizedBox(height: 8),
                    buildRsiChipRow('2. Induction Agents:', 'Induction'),
                    const SizedBox(height: 8),
                    buildRsiChipRow(
                        '3. Paralytic Agent (Single Select):', 'Paralytic'),
                    if (selectedRsiEntries.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: ClinicalColors.emergencyRed.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color:
                                  ClinicalColors.emergencyRed.withOpacity(0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Computed RSI Medication Block (Weight x mkdose):',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: ClinicalColors.emergencyRed),
                            ),
                            const SizedBox(height: 4),
                            ...selectedRsiEntries.map((entry) {
                              final line = _stripOrderTag(
                                  formatRsiEntryLine(entry, actualWt));
                              return Row(
                                children: [
                                  Expanded(
                                    child: Text('• $line',
                                        style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close, size: 15),
                                    onPressed: () => setDialogState(() =>
                                        selectedRsiEntries.remove(entry)),
                                  ),
                                ],
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                    const Divider(height: 20),
                    const Text(
                      'PART B — POST-INTUBATION ORDERS (AIRWAY, VENTILATOR & MEDICATIONS)',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: ClinicalColors.normalGreen),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ettSizeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'ETT Size (mm)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: ettDepthCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Depth at Lips (cm)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: tubeChoice,
                            isDense: true,
                            decoration: const InputDecoration(
                              labelText: 'Gastric Tube',
                              isDense: true,
                            ),
                            items: ['NGT', 'OGT', 'None']
                                .map((e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e,
                                        style:
                                            const TextStyle(fontSize: 12.5))))
                                .toList(),
                            onChanged: (v) =>
                                setDialogState(() => tubeChoice = v ?? 'NGT'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Text('Target mL/kg IBW: ',
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ...[6.0, 7.0, 8.0].map((factor) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('${factor.toInt()} mL/kg',
                                  style: const TextStyle(fontSize: 11)),
                              selected: modalMlPerKg == factor,
                              onSelected: (_) => setDialogState(() {
                                modalMlPerKg = factor;
                                refreshVt();
                              }),
                            ),
                          );
                        }),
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
                              labelText: 'Mode',
                              isDense: true,
                            ),
                            items: ['AC/VC', 'SIMV', 'AC/PC']
                                .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m,
                                        style: const TextStyle(fontSize: 12))))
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
                              labelText: 'Vt (mL)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: intubRrCtrl,
                            decoration: const InputDecoration(
                              labelText: 'RR (/min)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: intubFio2Ctrl,
                            decoration: const InputDecoration(
                              labelText: 'FiO2 (%)',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: intubPeepCtrl,
                            decoration: const InputDecoration(
                              labelText: 'PEEP',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Post-Intubation Analgesia, Sedation & Stress Ulcer Prophylaxis (from Medication Bank):',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 11.5),
                    ),
                    const SizedBox(height: 6),
                    if (_medBank.isEmpty)
                      const Text(
                        'No medications found in your Medication Bank yet. Add post-intubation drugs in Med Bank & Drip first.',
                        style: TextStyle(
                            fontSize: 12, color: ClinicalColors.emergencyRed),
                      )
                    else
                      Autocomplete<CustomMedication>(
                        displayStringForOption: _formatMedDisplayTitle,
                        optionsBuilder: (TextEditingValue val) {
                          final q = val.text.trim().toLowerCase();
                          if (q.isEmpty) {
                            return _medBank;
                          }
                          return _medBank.where((m) =>
                              m.genericName.toLowerCase().contains(q) ||
                              m.brandName.toLowerCase().contains(q) ||
                              m.route.toLowerCase().contains(q));
                        },
                        onSelected: (med) {
                          setDialogState(() {
                            if (!selectedPostIntubMeds
                                .any((x) => x.id == med.id)) {
                              selectedPostIntubMeds.add(med);
                            }
                          });
                        },
                        fieldViewBuilder:
                            (context, ctrl, focus, onFieldSubmitted) {
                          return TextField(
                            controller: ctrl,
                            focusNode: focus,
                            decoration: const InputDecoration(
                              hintText:
                                  'Search Medication Bank for Analgesia, Sedation (RASS 0 to -2) & PPI...',
                              prefixIcon: Icon(Icons.search, size: 18),
                              isDense: true,
                            ),
                          );
                        },
                      ),
                    if (selectedPostIntubMeds.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ...selectedPostIntubMeds.map((med) {
                        final line = _buildFormattedMedOrderLine(med,
                            overrideWeight: actualWt);
                        return ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: EdgeInsets.zero,
                          title: Text('• $line',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () => setDialogState(
                                () => selectedPostIntubMeds.remove(med)),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ClinicalColors.emergencyRed,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Apply Separated RSI & Post-Intubation Orders'),
              ),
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
    for (final entry in selectedRsiEntries) {
      updated.statMedications.add(formatRsiEntryLine(entry, actualWt));
    }

    final ibwTag = ibw != null
        ? ' [IBW ${ibw.toStringAsFixed(1)} kg @ ${_cleanNumber(modalMlPerKg)} mL/kg]'
        : '';
    final ventOrder =
        'Intubation -> Mechanical Ventilator ($intubVentMode, Vt ${intubVtCtrl.text.trim()} mL$ibwTag, RR ${intubRrCtrl.text.trim()}/min, FiO2 ${intubFio2Ctrl.text.trim()}%, PEEP ${intubPeepCtrl.text.trim()} cmH2O, target SpO2 92-96%)';
    updated.nursing['o2_support'] = ventOrder;

    updated.nursing['vitals'] =
        'Continuous ECG, SpO2, Waveform ETCO2; VS & Neuro (GCS, pupils) q15m x 1h, q30m x 2h, then q1h once stable; Strict Hourly I&O';

    updated.maintenanceMedications.removeWhere(_isPostIntubationLine);
    for (final med in selectedPostIntubMeds) {
      for (final singleLine in _buildFormattedMedOrderLines(med,
          overrideWeight: actualWt)) {
        updated.maintenanceMedications.add('POST-INTUB: $singleLine');
      }
    }

    updated.specialOrders.removeWhere(_isPostIntubationLine);
    final postIntubCareOrders = [
      'POST-INTUB: PRE-INTUBATION: Secure written informed consent for intubation & ICU care (or document life-saving rationale); pre-oxygenate with 100% O2 via NRBM/BVM x 3-5 mins; sniffing position / 30 deg HOB.',
      'POST-INTUB: ETT PLACEMENT: Insert ETT size ${ettSizeCtrl.text.trim()} mm, inflate cuff, secure at ${ettDepthCtrl.text.trim()} cm at lips/incisors; confirm via waveform/colorimetric ETCO2, bilateral breath sounds & absent epigastric sounds.',
      if (tubeChoice != 'None')
        'POST-INTUB: Insert $tubeChoice post-intubation.',
      'POST-INTUB: VENT & AIRWAY CARE: Check ETT cuff pressure q8h (maintain 20-30 cmH2O), suction ETT PRN aseptically, chlorhexidine oral care, DVT & pressure ulcer prophylaxis.',
    ];
    updated.specialOrders.addAll(postIntubCareOrders);

    const statIntubLabs = [
      'STAT PORTABLE CHEST AP (ETT & NGT)',
      '12 ECG',
      'ABG / VBG (20-30 MIN POST-VENT)',
    ];
    for (final lab in statIntubLabs) {
      if (!updated.labsSelected.contains(lab)) {
        updated.labsSelected.add(lab);
      }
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
    if (widget.orderSet == null) return;
    final lab = _customLabCtrl.text.trim();
    if (lab.isEmpty) return;
    final updated = widget.orderSet!.copyWith();
    if (!updated.labsSelected.contains(lab)) {
      updated.labsSelected.add(lab);
    }
    _customLabCtrl.clear();
    widget.onOrderUpdated(updated);
  }

  void _addSpecialOrderLine() {
    if (widget.orderSet == null) return;
    final line = _specialOrderFreeCtrl.text.trim();
    if (line.isEmpty) return;
    final updated = widget.orderSet!.copyWith();
    updated.specialOrders.add(line);
    _specialOrderFreeCtrl.clear();
    widget.onOrderUpdated(updated);
  }

  void _onSelectMedicationFromBank(CustomMedication med) {
    if (widget.orderSet == null) return;
    final formattedLines = _buildFormattedMedOrderLines(med);
    final isStatTarget = med.isEmergency ||
        med.route.toLowerCase().contains('drip') ||
        med.route.toLowerCase().contains('bolus');

    final updated = widget.orderSet!.copyWith();
    for (final line in formattedLines) {
      if (isStatTarget) {
        updated.statMedications.add(line);
      } else {
        updated.maintenanceMedications.add(line);
      }
    }
    widget.onOrderUpdated(updated);

    _medSearchCtrl.clear();
    _medSearchFocus.unfocus();
    setState(() {});
  }

  void _syncOrderFields({bool? checked}) {
    if (widget.orderSet == null) return;
    final isChecked = checked ?? widget.orderSet!.attendingInformedChecked;
    final updated = widget.orderSet!.copyWith(
      coManagement: _coMgmtCtrl.text.trim(),
      attendingInformedChecked: isChecked,
      attendingInformedName: _informedDrCtrl.text.trim(),
      attendingInformedTime: _informedTimeCtrl.text.trim(),
      reassessmentNote: _reassessmentCtrl.text.trim(),
    );
    updated.admission['room'] = _roomCtrl.text.trim();
    updated.admission['disposition'] = _dispositionCtrl.text.trim();
    updated.secondarySurvey['previous_labs'] = _prevLabsCtrl.text.trim();
    updated.secondarySurvey['refusal_types'] = _selectedRefusalTypes.join(',');
    updated.secondarySurvey['refusal_note'] = _refusalNoteCtrl.text.trim();
    if (_heightCtrl.text.trim().isNotEmpty) {
      updated.admission['height_cm'] = _heightCtrl.text.trim();
    }
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      updated.admission['service'] = _admittingDrCtrl.text.trim();
    }
    widget.onOrderUpdated(updated);
  }

  void _openPdfPreview() async {
    if (widget.orderSet == null) return;
    final syncedOrder = widget.orderSet!.copyWith(
      coManagement: _coMgmtCtrl.text.trim(),
      attendingInformedName: _informedDrCtrl.text.trim(),
      attendingInformedTime: _informedTimeCtrl.text.trim(),
      reassessmentNote: _reassessmentCtrl.text.trim(),
    );
    syncedOrder.admission['room'] = _roomCtrl.text.trim();
    syncedOrder.admission['disposition'] = _dispositionCtrl.text.trim();
    syncedOrder.secondarySurvey['previous_labs'] = _prevLabsCtrl.text.trim();
    syncedOrder.secondarySurvey['refusal_types'] =
        _selectedRefusalTypes.join(',');
    syncedOrder.secondarySurvey['refusal_note'] = _refusalNoteCtrl.text.trim();
    if (_heightCtrl.text.trim().isNotEmpty) {
      syncedOrder.admission['height_cm'] = _heightCtrl.text.trim();
    }
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      syncedOrder.admission['service'] = _admittingDrCtrl.text.trim();
    }
    widget.onOrderUpdated(syncedOrder);

    await _savePhysicianProfile();
    if (_nameCtrl.text.trim().isNotEmpty) {
      await _saveChartPerPatientName();
    }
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

    if (!isCpap && !isBipap && !isMechVent) {
      return const SizedBox.shrink();
    }

    final ibw = _computeIdealBodyWeightKg();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isIntubation
            ? ClinicalColors.emergencyRed.withOpacity(0.06)
            : ClinicalColors.normalGreen.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isIntubation
              ? ClinicalColors.emergencyRed.withOpacity(0.45)
              : ClinicalColors.normalGreen.withOpacity(0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isCpap
                      ? 'CPAP Settings (Single Continuous Pressure)'
                      : isBipap
                          ? 'BiPAP Settings (Bilevel IPAP / EPAP)'
                          : isIntubation
                              ? 'Intubation & Mechanical Ventilator Settings (Vt = IBW x mL/kg)'
                              : 'Mechanical Ventilator Settings (Vt = IBW x mL/kg)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: isIntubation
                        ? ClinicalColors.emergencyRed
                        : ClinicalColors.normalGreen,
                  ),
                ),
              ),
              if (isIntubation)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ClinicalColors.emergencyRed,
                    side: const BorderSide(color: ClinicalColors.emergencyRed),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _openIntubationProtocolDialog,
                  icon: const Icon(Icons.edit_note, size: 16),
                  label: const Text('Edit RSI / Post-Intubation',
                      style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (isCpap)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cpapPeepCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _syncRespiratorySettings('CPAP'),
                    decoration: const InputDecoration(
                      labelText: 'CPAP / PEEP (cmH2O)',
                      hintText: '5-12',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _cpapFio2Ctrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _syncRespiratorySettings('CPAP'),
                    decoration: const InputDecoration(
                      labelText: 'FiO2 (%)',
                      hintText: '21-100',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          if (isBipap)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _bipapIpapCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                    decoration: const InputDecoration(
                      labelText: 'IPAP (cmH2O)',
                      hintText: '10-20',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _bipapEpapCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                    decoration: const InputDecoration(
                      labelText: 'EPAP (cmH2O)',
                      hintText: '5-10',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _bipapFio2Ctrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                    decoration: const InputDecoration(
                      labelText: 'FiO2 (%)',
                      hintText: '21-100',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _bipapRateCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _syncRespiratorySettings('BiPAP'),
                    decoration: const InputDecoration(
                      labelText: 'Backup RR (opt)',
                      hintText: 'bpm',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          if (isMechVent) ...[
            Row(
              children: [
                Text(
                  ibw != null
                      ? 'IBW: ${ibw.toStringAsFixed(1)} kg  •  Target Vt:'
                      : 'Enter Ht (cm) above for IBW  •  Target Vt:',
                  style: const TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 6),
                ...[6.0, 7.0, 8.0].map((factor) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('${factor.toInt()} mL/kg',
                          style: const TextStyle(fontSize: 10.5)),
                      selected: _ventMlPerKg == factor,
                      onSelected: (_) {
                        setState(() {
                          _ventMlPerKg = factor;
                          _recalculateVentVtFromHeight();
                        });
                      },
                    ),
                  );
                }),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: _ventMode,
                    isDense: true,
                    decoration: const InputDecoration(
                      labelText: 'Mode',
                      isDense: true,
                    ),
                    items: ['AC/VC', 'AC/PC', 'SIMV', 'PSV']
                        .map((m) => DropdownMenuItem(
                              value: m,
                              child:
                                  Text(m, style: const TextStyle(fontSize: 12)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _ventMode = v);
                      _syncRespiratorySettings('Mechanical Ventilator');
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
                      labelText: 'TV (mL) / Pinsp (cmH2O)',
                      hintText: 'e.g., 420 mL or 14 cmH2O',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ventRrCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) =>
                        _syncRespiratorySettings('Mechanical Ventilator'),
                    decoration: const InputDecoration(
                      labelText: 'RR (bpm)',
                      hintText: '12-20',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _ventPeepCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) =>
                        _syncRespiratorySettings('Mechanical Ventilator'),
                    decoration: const InputDecoration(
                      labelText: 'PEEP (cmH2O)',
                      hintText: '5',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _ventFio2Ctrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) =>
                        _syncRespiratorySettings('Mechanical Ventilator'),
                    decoration: const InputDecoration(
                      labelText: 'FiO2 (%)',
                      hintText: '50',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Order line: $currentO2',
            style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic),
          ),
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
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Medication Bank is empty. Add medications in the Med Bank & Drip tab to insert orders here.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'Refresh Medication Bank',
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: _loadMedBank,
            ),
          ],
        ),
      );
    }

    final pinnedQuickMeds = _medBank
        .where((m) =>
            m.isEmergency ||
            m.route.toLowerCase().contains('drip') ||
            m.route.toLowerCase().contains('bolus'))
        .take(6)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Select from Medication Bank (${_medBank.length} drugs):',
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
            ),
            const SizedBox(width: 4),
            InkWell(
              onTap: _loadMedBank,
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.refresh, size: 15),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        RawAutocomplete<CustomMedication>(
          textEditingController: _medSearchCtrl,
          focusNode: _medSearchFocus,
          displayStringForOption: _formatMedDisplayTitle,
          optionsBuilder: (TextEditingValue textEditingValue) {
            final query = textEditingValue.text.trim().toLowerCase();
            if (query.isEmpty) {
              return const Iterable<CustomMedication>.empty();
            }
            return _medBank.where((med) =>
                med.genericName.toLowerCase().contains(query) ||
                med.brandName.toLowerCase().contains(query) ||
                med.route.toLowerCase().contains(query) ||
                med.frequency.toLowerCase().contains(query) ||
                _formatMedSubtitle(med).toLowerCase().contains(query));
          },
          onSelected: _onSelectMedicationFromBank,
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            return TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText:
                    'Search Medication Bank (e.g., Heparin, Ceftriaxone, Norepi)...',
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: controller.text.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          controller.clear();
                          setState(() {});
                        },
                      )
                    : null,
                isDense: true,
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 260,
                    maxWidth: 520,
                  ),
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: options.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final med = options.elementAt(index);
                      final isStat = med.isEmergency ||
                          med.route.toLowerCase().contains('drip') ||
                          med.route.toLowerCase().contains('bolus');
                      return ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text(
                          _formatMedDisplayTitle(med),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          _formatMedSubtitle(med),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (isStat
                                    ? ClinicalColors.emergencyRed
                                    : ClinicalColors.normalGreen)
                                .withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isStat ? '+ STAT' : '+ Maint',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isStat
                                  ? ClinicalColors.emergencyRed
                                  : ClinicalColors.normalGreen,
                            ),
                          ),
                        ),
                        onTap: () => onSelected(med),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        if (pinnedQuickMeds.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: pinnedQuickMeds.map((m) {
              return ActionChip(
                label: Text('+ ${_formatMedDisplayTitle(m)}',
                    style: const TextStyle(fontSize: 11)),
                onPressed: () => _onSelectMedicationFromBank(m),
              );
            }).toList(),
          ),
        ],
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

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(
            border:
                Border(bottom: BorderSide(color: ClinicalColors.subtleBorder)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _facilityCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Form Title',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Patient Name (Required to Save)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: _weightCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Wt (kg)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: _heightCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) {
                        setState(() {
                          _recalculateVentVtFromHeight();
                        });
                        _syncHeaderAdmissionFields();
                      },
                      decoration: const InputDecoration(
                        labelText: 'Ht (cm)',
                        hintText: 'IBW',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 74,
                    child: TextField(
                      controller: _egfrCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'eGFR',
                        hintText: 'mL/min',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _ageSexCtrl,
                      onChanged: (_) {
                        setState(() {
                          _recalculateVentVtFromHeight();
                          if (_detectMinorOrComatose() &&
                              !_isComatoseOrMinor &&
                              _selectedRefusalTypes.isNotEmpty) {
                            _isComatoseOrMinor = true;
                            _refreshRefusalNoteAndSync();
                          }
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: 'Age / Sex',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _roomCtrl,
                      onChanged: (_) => _syncHeaderAdmissionFields(),
                      decoration: const InputDecoration(
                        labelText: 'Room / Unit',
                        isDense: true,
                      ),
                    ),
                  ),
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
                        labelText: 'Disposition',
                        isDense: true,
                      ),
                      items: _dispositionOptions
                          .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text(d,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() => _dispositionCtrl.text = val);
                        _syncHeaderAdmissionFields();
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
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Set Current Time Now',
                              icon: const Icon(Icons.update, size: 18),
                              onPressed: () => setState(() {
                                _dateTimeCtrl.text =
                                    DateFormat('MM/dd/yyyy HH:mm')
                                        .format(DateTime.now());
                              }),
                            ),
                            IconButton(
                              tooltip: 'Pick Date & Time',
                              icon: const Icon(Icons.calendar_today, size: 16),
                              onPressed: _pickCustomDateTime,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _doctorNameCtrl,
                      onChanged: (_) => _savePhysicianProfile(),
                      decoration: const InputDecoration(
                        labelText: 'Ordering Doctor',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _licenseCtrl,
                      onChanged: (_) => _savePhysicianProfile(),
                      decoration: const InputDecoration(
                        labelText: 'License No.',
                        isDense: true,
                      ),
                    ),
                  ),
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
                        labelText: 'Admitting Physician',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final synced = o.copyWith();
                      synced.admission['room'] = _roomCtrl.text.trim();
                      synced.admission['disposition'] =
                          _dispositionCtrl.text.trim();
                      synced.secondarySurvey['previous_labs'] =
                          _prevLabsCtrl.text.trim();
                      synced.secondarySurvey['refusal_types'] =
                          _selectedRefusalTypes.join(',');
                      synced.secondarySurvey['refusal_note'] =
                          _refusalNoteCtrl.text.trim();
                      if (_heightCtrl.text.trim().isNotEmpty) {
                        synced.admission['height_cm'] = _heightCtrl.text.trim();
                      }
                      if (_admittingDrCtrl.text.trim().isNotEmpty) {
                        synced.admission['service'] =
                            _admittingDrCtrl.text.trim();
                      }
                      final edited = await Navigator.push<DoctorOrderSet>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ManualOrderBuilderScreen(initialOrderSet: synced),
                        ),
                      );
                      if (edited != null) {
                        final newRoom = (edited.admission['room'] ?? '').trim();
                        final newDisp =
                            (edited.admission['disposition'] ?? '').trim();
                        final newService =
                            (edited.admission['service'] ?? '').trim();
                        setState(() {
                          if (newRoom.isNotEmpty) _roomCtrl.text = newRoom;
                          if (newDisp.isNotEmpty) {
                            _dispositionCtrl.text = newDisp;
                          }
                          if (newService.isNotEmpty &&
                              !newService.contains('______')) {
                            _admittingDrCtrl.text = newService;
                          }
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
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _saveChartPerPatientName,
                    icon: const Icon(Icons.save_outlined, size: 17),
                    label: const Text('Save Chart'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ClinicalColors.emergencyRed,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _openPdfPreview,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Preview & Print'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Builder(
                builder: (context) {
                  final liveAlerts =
                      ClinicalSafetyService.auditOrderBeforePrint(
                    orderSet: o,
                    weightKg: _weightKg,
                    egfrMlMin: _egfrMlMin,
                  );
                  return _MinimalSectionCard(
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
                                fontWeight: FontWeight.w600),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: liveAlerts
                                .map((al) => Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '[${al.category}] ${al.title}: ${al.detail}',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: ClinicalColors
                                                    .emergencyRed),
                                          ),
                                          if (al.suggestedAdjustment.isNotEmpty)
                                            Text(
                                              'Guardrail: ${al.suggestedAdjustment}',
                                              style: const TextStyle(
                                                  fontSize: 11.5),
                                            ),
                                        ],
                                      ),
                                    ))
                                .toList(),
                          ),
                  );
                },
              ),
              _MinimalSectionCard(
                title: 'HIGH-RISK RED SIGNS',
                accent: ClinicalColors.emergencyRed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: ['Red', 'Yellow', 'Green'].map((cat) {
                        final selected = o.triageCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('Triage: $cat',
                                style: const TextStyle(fontSize: 11.5)),
                            selected: selected,
                            onSelected: (_) => widget.onOrderUpdated(
                                o.copyWith(triageCategory: cat)),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        ..._individualRedSigns,
                        ...extraRedSigns,
                      ].map((sign) {
                        final active = o.highRiskRedSigns.contains(sign);
                        return FilterChip(
                          label:
                              Text(sign, style: const TextStyle(fontSize: 11)),
                          selected: active,
                          checkmarkColor: ClinicalColors.emergencyRed,
                          selectedColor:
                              ClinicalColors.emergencyRed.withOpacity(0.14),
                          onSelected: (v) => _toggleRedSign(sign, v),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customRedSignCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Add custom high-risk sign...',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ClinicalColors.emergencyRed,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _addEncodedRedSign,
                          child: const Text('+ Add Sign'),
                        ),
                      ],
                    ),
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
                    const SizedBox(height: 2),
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
                    const SizedBox(height: 2),
                    Text(
                      'S: $displaySymptoms | A: ${o.secondarySurvey['allergies'] ?? 'NKDA'} | M: ${o.secondarySurvey['medications'] ?? ''} | P: ${o.secondarySurvey['past_history'] ?? ''} | L: ${o.secondarySurvey['last_meal'] ?? ''} | E: ${o.secondarySurvey['events'] ?? ''}',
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
                            'Enter previous laboratories and imaging results (or leave blank if none)...',
                        isDense: true,
                      ),
                    ),
                    const Divider(height: 14),
                    Text('4. Diagnosis: ${o.workingImpression}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (o.coManagement.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('Co-Management: ${o.coManagement}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    const Divider(height: 14),
                    const Text(
                      '5. Refusal / Medicolegal Documentation (HAMA, DNR, DNI, Treatment Refusal):',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: ClinicalColors.emergencyRed),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _refusalOptions.map((opt) {
                        final selected = _selectedRefusalTypes.contains(opt);
                        return FilterChip(
                          label: Text(opt,
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w600)),
                          selected: selected,
                          checkmarkColor: ClinicalColors.emergencyRed,
                          selectedColor:
                              ClinicalColors.emergencyRed.withOpacity(0.14),
                          onSelected: (val) {
                            setState(() {
                              if (val) {
                                _selectedRefusalTypes.add(opt);
                                if (_detectMinorOrComatose()) {
                                  _isComatoseOrMinor = true;
                                }
                              } else {
                                _selectedRefusalTypes.remove(opt);
                              }
                              _refreshRefusalNoteAndSync();
                            });
                          },
                        );
                      }).toList(),
                    ),
                    if (_selectedRefusalTypes.isNotEmpty) ...[
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: ClinicalColors.emergencyRed,
                        value: _isComatoseOrMinor,
                        onChanged: (val) {
                          setState(() {
                            _isComatoseOrMinor = val ?? false;
                            _refreshRefusalNoteAndSync();
                          });
                        },
                        title: const Text(
                          "Patient is comatose or minor (<18 yrs) — document as Patient's family/relatives",
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextField(
                        controller: _refusalNoteCtrl,
                        maxLines: 3,
                        onChanged: (_) => _syncOrderFields(),
                        decoration: const InputDecoration(
                          labelText: 'Refusal Documentation in Progress Note',
                          isDense: true,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      '6. Physician: ${_doctorNameCtrl.text.trim()} (PRC Lic. No. ${_licenseCtrl.text.trim()})',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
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
                        final selected = (opt == 'CPAP' &&
                                lowerO2.startsWith('cpap')) ||
                            (opt == 'BiPAP' && lowerO2.startsWith('bipap')) ||
                            (opt == 'Mechanical Ventilator' &&
                                lowerO2.startsWith('mechanical ventilator')) ||
                            (opt == 'Intubation' &&
                                (lowerO2.startsWith('intubation') ||
                                    _forIntubation)) ||
                            currentO2 == opt;
                        return FilterChip(
                          label: Text(
                            opt,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: opt == 'Intubation'
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                              color: opt == 'Intubation'
                                  ? ClinicalColors.emergencyRed
                                  : null,
                            ),
                          ),
                          selected: selected,
                          selectedColor: opt == 'Intubation'
                              ? ClinicalColors.emergencyRed.withOpacity(0.16)
                              : null,
                          checkmarkColor: opt == 'Intubation'
                              ? ClinicalColors.emergencyRed
                              : null,
                          onSelected: (_) => _selectO2Checkbox(opt),
                        );
                      }).toList(),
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
                      children: _quickMonitoringCheckboxes.map((opt) {
                        final selected =
                            currentVitalsLower.contains(opt.toLowerCase());
                        return FilterChip(
                          label:
                              Text(opt, style: const TextStyle(fontSize: 11.5)),
                          selected: selected,
                          onSelected: (v) => _toggleMonitoringCheckbox(opt, v),
                        );
                      }).toList(),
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
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customLabCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Add lab or imaging...',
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
                          onPressed: _addManualLabOrImaging,
                          child: const Text('+ Add Lab'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: o.labsSelected
                          .map((lab) => InputChip(
                                label: Text(lab,
                                    style: const TextStyle(fontSize: 12)),
                                onDeleted: () {
                                  final updated = o.copyWith();
                                  updated.labsSelected.remove(lab);
                                  widget.onOrderUpdated(updated);
                                },
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ),
              if (rsiEntries.isNotEmpty)
                _MinimalSectionCard(
                  title: 'RAPID SEQUENCE INTUBATION (RSI) MEDICATIONS',
                  accent: ClinicalColors.emergencyRed,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...rsiEntries.map((entry) => Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    '• ${w(_stripOrderTag(entry.value))}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.close, size: 15),
                                onPressed: () {
                                  final updated = o.copyWith();
                                  updated.statMedications.removeAt(entry.key);
                                  widget.onOrderUpdated(updated);
                                },
                              ),
                            ],
                          )),
                    ],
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
                      if (postIntubCareEntries.isNotEmpty) ...[
                        const Text('Airway, ETT & Ventilator Bundle:',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: ClinicalColors.normalGreen)),
                        ...postIntubCareEntries.map((entry) => Row(
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                        '• ${w(_stripOrderTag(entry.value))}'),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.close, size: 15),
                                  onPressed: () {
                                    final updated = o.copyWith();
                                    updated.specialOrders.removeAt(entry.key);
                                    widget.onOrderUpdated(updated);
                                  },
                                ),
                              ],
                            )),
                      ],
                      if (postIntubMedEntries.isNotEmpty) ...[
                        if (postIntubCareEntries.isNotEmpty)
                          const SizedBox(height: 8),
                        const Text(
                            'Post-Intubation Analgesia, Sedation & Prophylaxis:',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: ClinicalColors.normalGreen)),
                        ...postIntubMedEntries.map((entry) => Row(
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                        '• ${w(_stripOrderTag(entry.value))}'),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.close, size: 15),
                                  onPressed: () {
                                    final updated = o.copyWith();
                                    updated.maintenanceMedications
                                        .removeAt(entry.key);
                                    widget.onOrderUpdated(updated);
                                  },
                                ),
                              ],
                            )),
                      ],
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
                    ...generalStatEntries.map((entry) => Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text('• ${w(entry.value)}'),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 15),
                              onPressed: () {
                                final updated = o.copyWith();
                                updated.statMedications.removeAt(entry.key);
                                widget.onOrderUpdated(updated);
                              },
                            ),
                          ],
                        )),
                    const SizedBox(height: 8),
                    const Text('IV Fluids & Maintenance Medications:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: ClinicalColors.normalGreen)),
                    ...o.ivFluids.asMap().entries.map((entry) => Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text('• ${w(entry.value)}'),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 15),
                              onPressed: () {
                                final updated = o.copyWith();
                                updated.ivFluids.removeAt(entry.key);
                                widget.onOrderUpdated(updated);
                              },
                            ),
                          ],
                        )),
                    ...generalMaintEntries.map((entry) => Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text('• ${w(entry.value)}'),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 15),
                              onPressed: () {
                                final updated = o.copyWith();
                                updated.maintenanceMedications
                                    .removeAt(entry.key);
                                widget.onOrderUpdated(updated);
                              },
                            ),
                          ],
                        )),
                  ],
                ),
              ),
              _MinimalSectionCard(
                title: 'SPECIAL ORDERS & REASSESSMENT',
                accent: ClinicalColors.inkPrimary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _specialOrderFreeCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText: 'Type special orders...',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _addSpecialOrderLine,
                          child: const Text('+ Add'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...generalSpecialEntries.map((entry) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('• ${w(entry.value)}',
                              style: const TextStyle(fontSize: 13)),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () {
                              final updated = o.copyWith();
                              updated.specialOrders.removeAt(entry.key);
                              widget.onOrderUpdated(updated);
                            },
                          ),
                        )),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _reassessmentCtrl,
                      maxLines: 2,
                      onChanged: (_) => _syncOrderFields(),
                      decoration: const InputDecoration(
                        labelText: 'Reassessment / Repeat Vitals',
                        isDense: true,
                      ),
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
                        isDense: true,
                      ),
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
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _informedDrCtrl,
                            onChanged: (_) => _syncOrderFields(),
                            decoration: const InputDecoration(
                              labelText: 'Dr. (Name)',
                              isDense: true,
                            ),
                          ),
                        ),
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
                                tooltip: 'Stamp Current Time',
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
                      ],
                    ),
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
  final String id;
  final String phase;
  final String chipLabel;
  final String drugName;
  final double mkDose;
  final String doseUnit;
  final double concPerMl;
  final String concUnit;
  final String route;
  final double? maxDoseCap;
  final String? clinicalNote;

  const _RsiDrugOption({
    required this.id,
    required this.phase,
    required this.chipLabel,
    required this.drugName,
    required this.mkDose,
    required this.doseUnit,
    required this.concPerMl,
    required this.concUnit,
    required this.route,
    this.maxDoseCap,
    this.clinicalNote,
  });
}

class _SelectedRsiEntry {
  final _RsiDrugOption option;

  const _SelectedRsiEntry({required this.option});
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

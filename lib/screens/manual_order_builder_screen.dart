import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../models/order_set_model.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';

class ManualOrderBuilderScreen extends StatefulWidget {
  final DoctorOrderSet? initialOrderSet;

  const ManualOrderBuilderScreen({super.key, this.initialOrderSet});

  @override
  State<ManualOrderBuilderScreen> createState() =>
      _ManualOrderBuilderScreenState();
}

class _ManualOrderBuilderScreenState extends State<ManualOrderBuilderScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _airwayCtrl;
  late TextEditingController _breathingCtrl;
  late TextEditingController _circCtrl;
  late TextEditingController _disabilityCtrl;
  late TextEditingController _exposureCtrl;
  late TextEditingController _sympCtrl;
  late TextEditingController _allergyCtrl;
  late TextEditingController _medsHistCtrl;
  late TextEditingController _pmhCtrl;
  late TextEditingController _lastMealCtrl;
  late TextEditingController _eventsCtrl;
  late TextEditingController _impressionCtrl;
  late TextEditingController _serviceCtrl;
  late TextEditingController _dispositionCtrl;
  late TextEditingController _dietCtrl;
  late TextEditingController _activityCtrl;
  late TextEditingController _o2Ctrl;
  late TextEditingController _vitalsCtrl;
  late TextEditingController _ivCtrl;
  late TextEditingController _statMedsCtrl;
  late TextEditingController _maintMedsCtrl;
  late TextEditingController _specialCtrl;
  late TextEditingController _wofCtrl;
  late TextEditingController _referCtrl;

  final _manualLabCtrl = TextEditingController();
  final _quickFreeTypeCtrl = TextEditingController();
  final _medSearchCtrl = TextEditingController();
  final _medSearchFocus = FocusNode();
  String _quickTargetSection = 'STAT Medications';

  List<CustomMedication> _medBank = [];
  bool _isEmergency = true;

  final List<String> _airwayOptions = [
    'Patent, self-maintained',
    'No stridor or secretions',
    'OPA / NPA in place',
    'ETT in place, equal breath sounds',
    'Threatened airway / stridor',
  ];

  final List<String> _breathingOptions = [
    'Symmetrical chest expansion',
    'Clear breath sounds',
    'SpO2 >= 95% on Room Air',
    'Tachypneic',
    'Bibasilar crackles / rales',
    'Diffuse wheezing',
    'Subcostal / intercostal retractions',
  ];

  final List<String> _circOptions = [
    'Normotensive',
    'Regular rhythm',
    'Strong peripheral pulses, CRT < 2s',
    'Tachycardic',
    'Hypertensive (>= 180/110)',
    'Hypotensive (SBP < 90 / MAP < 65)',
    'Cold, clammy extremities',
  ];

  final List<String> _disabilityOptions = [
    'GCS 15 (E4V5M6)',
    'Pupils 2-3mm EBRTL',
    'No focal neuro deficit',
    'Drowsy / Lethargic',
    'RBS/CBG checked',
  ];

  final List<String> _o2Options = [
    'Room Air (O2 ONLY if SpO2 < 94%)',
    'O2 via Nasal Cannula 2-4 LPM',
    'O2 via Face Mask 6-10 LPM',
    'O2 via NRBM 10-15 LPM',
    'CPAP (FiO2 60%, PEEP 7 cmH2O)',
    'BiPAP (IPAP 12 / EPAP 6)',
    'Mechanical Ventilator (AC/VC)',
  ];

  final List<String> _monitoringOptions = [
    'Hook to Cardiac Monitor',
    'Continuous Pulse Oximetry',
    'Vitals Q15 min',
    'Vitals Q30 min',
    'Vitals Q1 hr',
    'Vitals Q4 hrs',
    'Strict Hourly I&O',
    'I&O Qshift',
  ];

  final List<String> _dietOptions = [
    'NPO',
    'NPO except medications',
    'DAT (Diet as Tolerated)',
    'Low Salt, Low Fat Diet',
    'Soft / Non-irritating Diet',
    'Diabetic Diet',
  ];

  final List<String> _activityOptions = [
    'Complete bed rest without BRP',
    'Bed rest with bathroom privileges',
    'Moderate high back rest (30-45 deg)',
    'Fall precautions',
  ];

  final List<String> _availableLabs = [
    'CBC, PLATELET COUNT',
    'BLOOD TYPING',
    '12 ECG',
    'CHEST AP',
    'TROP 1',
    'S. CREATININE',
    'S. BUN',
    'PRO-BNP',
    'CBG',
    'S. ELECTROLYTES (NA, K, CL)',
    'S. MG, ICAL',
    'ABG / VBG',
    'PT/PTT',
    'ALST/AST',
    'ALKA PHOS',
    'BILIRUBIN',
    'ALBUMIN',
    'URINALYSIS',
    'PREGNANCY TEST',
    'STOOL EXAM',
    'POCUS',
    'UTZ WHOLE ABDOMEN',
    'PELVIS AP',
    'CRANIUM PLAIN CT',
  ];
  late Set<String> _selectedLabs;

  @override
  void initState() {
    super.initState();
    _loadMedBank();
    final o = widget.initialOrderSet;
    _isEmergency = o?.isEmergency ?? true;
    _titleCtrl = TextEditingController(text: o?.title ?? '');
    _airwayCtrl = TextEditingController(
        text: o?.primarySurvey['airway'] ??
            'Patent, self-maintained, No stridor or secretions');
    _breathingCtrl = TextEditingController(
        text: o?.primarySurvey['breathing'] ??
            'Symmetrical chest expansion, Clear breath sounds, SpO2 >= 95% on Room Air');
    _circCtrl = TextEditingController(
        text: o?.primarySurvey['circulation'] ??
            'Normotensive, Regular rhythm, Strong peripheral pulses, CRT < 2s');
    _disabilityCtrl = TextEditingController(
        text: o?.primarySurvey['disability'] ??
            'GCS 15 (E4V5M6), Pupils 2-3mm EBRTL, No focal neuro deficit');
    _exposureCtrl = TextEditingController(
        text: o?.primarySurvey['exposure'] ??
            'No acute trauma or active bleeding noted');
    _sympCtrl = TextEditingController(text: o?.secondarySurvey['symptoms'] ?? '');
    _allergyCtrl =
        TextEditingController(text: o?.secondarySurvey['allergies'] ?? 'NKDA');
    _medsHistCtrl =
        TextEditingController(text: o?.secondarySurvey['medications'] ?? '');
    _pmhCtrl =
        TextEditingController(text: o?.secondarySurvey['past_history'] ?? '');
    _lastMealCtrl =
        TextEditingController(text: o?.secondarySurvey['last_meal'] ?? '');
    _eventsCtrl = TextEditingController(text: o?.secondarySurvey['events'] ?? '');
    _impressionCtrl = TextEditingController(text: o?.workingImpression ?? '');
    _serviceCtrl = TextEditingController(
        text: o?.admission['service'] ??
            'Please admit under the service of Dr. ______________; inform AP once admitted.');
    _dispositionCtrl = TextEditingController(
        text: o?.admission['disposition'] ?? 'ER / Ward / ICU');
    _dietCtrl = TextEditingController(
        text: o?.admission['diet'] ?? 'DAT (Diet as Tolerated)');
    _activityCtrl = TextEditingController(
        text: o?.admission['activity'] ?? 'Bed rest with bathroom privileges');
    _o2Ctrl = TextEditingController(
        text: o?.nursing['o2_support'] ?? 'Room Air (O2 ONLY if SpO2 < 94%)');
    _vitalsCtrl = TextEditingController(
        text: o?.nursing['vitals'] ?? 'Vitals Q1 hr, I&O Qshift');
    _ivCtrl = TextEditingController(
        text: (o?.ivFluids ?? ['Line 1: 1L PNSS to run at 120 cc/hr x 3 cycles'])
            .join('\n'));
    _statMedsCtrl =
        TextEditingController(text: (o?.statMedications ?? []).join('\n'));
    _maintMedsCtrl = TextEditingController(
        text: (o?.maintenanceMedications ?? []).join('\n'));
    _specialCtrl = TextEditingController(
        text: (o?.specialOrders ??
                [
                  'Please inform Attending Physician once received at room and relay all results.'
                ])
            .join('\n'));
    _wofCtrl = TextEditingController(
        text: o?.wof ??
            'Notify MD for SBP < 90, HR < 60 or > 100, desaturation, or worsening symptoms.');
    _referCtrl = TextEditingController(
        text: o?.referrals ?? 'Refer to specialty service as indicated.');
    _selectedLabs =
        Set<String>.from(o?.labsSelected ?? ['CBC, PLATELET COUNT', '12 ECG']);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _airwayCtrl.dispose();
    _breathingCtrl.dispose();
    _circCtrl.dispose();
    _disabilityCtrl.dispose();
    _exposureCtrl.dispose();
    _sympCtrl.dispose();
    _allergyCtrl.dispose();
    _medsHistCtrl.dispose();
    _pmhCtrl.dispose();
    _lastMealCtrl.dispose();
    _eventsCtrl.dispose();
    _impressionCtrl.dispose();
    _serviceCtrl.dispose();
    _dispositionCtrl.dispose();
    _dietCtrl.dispose();
    _activityCtrl.dispose();
    _o2Ctrl.dispose();
    _vitalsCtrl.dispose();
    _ivCtrl.dispose();
    _statMedsCtrl.dispose();
    _maintMedsCtrl.dispose();
    _specialCtrl.dispose();
    _wofCtrl.dispose();
    _referCtrl.dispose();
    _manualLabCtrl.dispose();
    _quickFreeTypeCtrl.dispose();
    _medSearchCtrl.dispose();
    _medSearchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadMedBank() async {
    final list = await LocalDbService.getMedications();
    if (!mounted) return;

    final seen = <String>{};
    final deduplicated = <CustomMedication>[];
    for (final med in list) {
      final key =
          '${med.genericName.trim().toLowerCase()}\vert{}${med.doseValue}|${med.doseUnit.trim().toLowerCase()}\vert{}${med.route.trim().toLowerCase()}';
      if (seen.add(key)) {
        deduplicated.add(med);
      }
    }

    setState(() => _medBank = deduplicated);
  }

  void _selectMedicationFromBank(CustomMedication med) {
    final line =
        '${med.genericName}:${med.doseValue} ${med.doseUnit}${med.frequency}';
    if (med.isEmergency || med.route == 'Continuous Drip') {
      _appendLineToController(_statMedsCtrl, line);
    } else {
      _appendLineToController(_maintMedsCtrl, line);
    }
    _medSearchCtrl.clear();
    _medSearchFocus.unfocus();
  }

  void _addCustomLab() {
    final lab = _manualLabCtrl.text.trim();
    if (lab.isEmpty) return;
    setState(() {
      if (!_availableLabs.contains(lab)) {
        _availableLabs.add(lab);
      }
      _selectedLabs.add(lab);
      _manualLabCtrl.clear();
    });
  }

  void _appendLineToController(TextEditingController ctrl, String line) {
    setState(() {
      final current = ctrl.text.trim();
      ctrl.text = current.isEmpty ? line : '$current\n$line';
    });
  }

  void _insertFreeTypedOrder() {
    final text = _quickFreeTypeCtrl.text.trim();
    if (text.isEmpty) return;

    if (_quickTargetSection == 'STAT Medications') {
      _appendLineToController(_statMedsCtrl, text);
    } else if (_quickTargetSection == 'Maintenance Medications') {
      _appendLineToController(_maintMedsCtrl, text);
    } else if (_quickTargetSection == 'IV Fluids') {
      _appendLineToController(_ivCtrl, text);
    } else {
      _appendLineToController(_specialCtrl, text);
    }
    _quickFreeTypeCtrl.clear();
  }

  void _save() {
    final fallbackTitle = _impressionCtrl.text.trim().isEmpty
        ? 'Custom Doctor\'s Order'
        : _impressionCtrl.text.trim();

    final result = DoctorOrderSet(
      id: widget.initialOrderSet?.id ?? const Uuid().v4(),
      title: _titleCtrl.text.trim().isEmpty
          ? fallbackTitle
          : _titleCtrl.text.trim(),
      category: _isEmergency ? 'Emergency' : 'Routine / Ward',
      isEmergency: _isEmergency,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      primarySurvey: {
        'airway': _airwayCtrl.text,
        'breathing': _breathingCtrl.text,
        'circulation': _circCtrl.text,
        'disability': _disabilityCtrl.text,
        'exposure

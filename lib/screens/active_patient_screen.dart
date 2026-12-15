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
  final _egfrCtrl = TextEditingController();
  late TextEditingController _dateTimeCtrl;

  final _doctorNameCtrl =
      TextEditingController(text: 'FREOMEL RYAN E. JANUTO, MD');
  final _licenseCtrl = TextEditingController(text: '145966');
  final _admittingDrCtrl = TextEditingController();

  final _customLabCtrl = TextEditingController();
  final _customRedSignCtrl = TextEditingController();
  final _coMgmtCtrl = TextEditingController();
  final _specialOrderFreeCtrl = TextEditingController();
  final _freeTypeOrderCtrl = TextEditingController();
  final _medSearchCtrl = TextEditingController();
  final _medSearchFocus = FocusNode();
  final _reassessmentCtrl = TextEditingController();
  late TextEditingController _informedDrCtrl;
  late TextEditingController _informedTimeCtrl;

  // CPAP controllers
  final _cpapPeepCtrl = TextEditingController(text: '5');
  final _cpapFio2Ctrl = TextEditingController(text: '40');

  // BiPAP controllers
  final _bipapIpapCtrl = TextEditingController(text: '12');
  final _bipapEpapCtrl = TextEditingController(text: '5');
  final _bipapFio2Ctrl = TextEditingController(text: '50');
  final _bipapRateCtrl = TextEditingController(text: '');

  // Mechanical Ventilator controllers
  String _ventMode = 'AC/VC';
  final _ventTvPinspCtrl = TextEditingController(text: '420 mL');
  final _ventRrCtrl = TextEditingController(text: '14');
  final _ventPeepCtrl = TextEditingController(text: '5');
  final _ventFio2Ctrl = TextEditingController(text: '50');

  bool _addAsStat = true;
  bool _isWeightBasedOrder = false;
  List<CustomMedication> _medBank = [];
  String? _currentSavedPatientId;

  final List<String> _dispositionOptions = [
    'Admit',
    'Transfer',
    'Discharge',
    'HAMA',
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
  double? get _egfrMlMin => double.tryParse(_egfrCtrl.text.trim());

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
    _egfrCtrl.dispose();
    _dateTimeCtrl.dispose();
    _doctorNameCtrl.dispose();
    _licenseCtrl.dispose();
    _admittingDrCtrl.dispose();
    _customLabCtrl.dispose();
    _customRedSignCtrl.dispose();
    _coMgmtCtrl.dispose();
    _specialOrderFreeCtrl.dispose();
    _freeTypeOrderCtrl.dispose();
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

  String _extractInfusionDuration(CustomMedication med) {
    final note = med.notes.trim();
    if (note.toLowerCase().startsWith('duration:')) {
      final raw = note.substring('duration:'.length).trim();
      final firstPart = raw.split('|').first.trim();
      if (firstPart.isNotEmpty) return firstPart;
    }
    return '1hr';
  }

  String _formatMedDisplayTitle(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    return b.isEmpty ? g : '$g ($b)';
  }

  String _formatMedSubtitle(CustomMedication med) {
    final cleanVal = _cleanNumber(med.doseValue);
    final isFlat = med.doseUnit == 'mg/dose' || med.doseUnit == 'g/dose';
    final doseText = isFlat
        ? '$cleanVal ${med.doseUnit.replaceAll('/dose', '')}'
        : '$cleanVal ${med.doseUnit}';
    final isInfusion = med.route.toLowerCase().contains('infusion');
    final durationPart =
        isInfusion ? ' • run for ${_extractInfusionDuration(med)}' : '';
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' • ${med.frequency.trim()}';
    return '$doseText • ${med.route}$durationPart$freqPart';
  }

  String _buildFormattedMedOrderLine(CustomMedication med) {
    final name = _formatMedDisplayTitle(med);
    final cleanVal = _cleanNumber(med.doseValue);
    final isFlat = med.doseUnit == 'mg/dose' || med.doseUnit == 'g/dose';
    final isInfusion = med.route.toLowerCase().contains('infusion');
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';

    if (isInfusion) {
      final duration = _extractInfusionDuration(med);
      if (isFlat) {
        final unitShort = med.doseUnit == 'g/dose' ? 'g' : 'mg';
        return '$name: $cleanVal $unitShort IV as an infusion to run for $duration$freqPart'
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }
      return '$name: $cleanVal ${med.doseUnit} IV as an infusion to run for $duration$freqPart'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    if (isFlat) {
      final unitShort = med.doseUnit == 'g/dose' ? 'g' : 'mg';
      return '$name: $cleanVal $unitShort ${med.route.trim()}$freqPart'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    return '$name: $cleanVal ${med.doseUnit} ${med.route.trim()}$freqPart'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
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

    final orderDisp = (o?.admission['disposition'] ?? '').trim();
    if (_dispositionOptions.contains(orderDisp)) {
      _dispositionCtrl.text = orderDisp;
    } else if (orderDisp.isNotEmpty && !orderDisp.contains('/')) {
      _dispositionCtrl.text = orderDisp;
    } else {
      _dispositionCtrl.text = 'Admit';
    }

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
    updated.admission['room'] = _roomCtrl.text.trim();
    updated.admission['disposition'] = _dispositionCtrl.text.trim();
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      updated.admission['service'] = _admittingDrCtrl.text.trim();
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
    final tvOrP = _ventTvPinspCtrl.text.trim().isEmpty
        ? '420 mL'
        : _ventTvPinspCtrl.text.trim();
    final rr = _ventRrCtrl.text.trim().isEmpty ? '14' : _ventRrCtrl.text.trim();
    final peep =
        _ventPeepCtrl.text.trim().isEmpty ? '5' : _ventPeepCtrl.text.trim();
    final fio2 =
        _ventFio2Ctrl.text.trim().isEmpty ? '50' : _ventFio2Ctrl.text.trim();
    return 'Mechanical Ventilator ($_ventMode, TV/Pinsp $tvOrP, RR $rr bpm, PEEP $peep cmH2O, FiO2 $fio2%)';
  }

  void _selectO2Checkbox(String item) {
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    if (item == 'CPAP') {
      updated.nursing['o2_support'] = _composeCpapOrder();
    } else if (item == 'BiPAP') {
      updated.nursing['o2_support'] = _composeBipapOrder();
    } else if (item == 'Mechanical Ventilator') {
      updated.nursing['o2_support'] = _composeMechVentOrder();
    } else {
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

  void _addMedLineToChart(String rawLine, {bool? forceStat}) {
    if (widget.orderSet == null) return;
    String line = rawLine.trim();
    if (line.isEmpty) return;
    if (_isWeightBasedOrder && !line.contains('{WEIGHT*')) {
      final match = RegExp(
              r'(\d+(?:\.\d+)?)\s*(mg/kg/dose|mg/kg/day|mcg/kg/min)',
              caseSensitive: false)
          .firstMatch(line);
      if (match != null) {
        final factor = match.group(1)!;
        line = line.replaceFirst(match.group(1)!, '{WEIGHT*$factor}');
      }
    }

    final updated = widget.orderSet!.copyWith();
    final targetStat = forceStat ?? _addAsStat;
    if (targetStat) {
      updated.statMedications.add(line);
    } else {
      updated.maintenanceMedications.add(line);
    }
    widget.onOrderUpdated(updated);
  }

  void _onSelectMedicationFromBank(CustomMedication med) {
    final formattedLine = _buildFormattedMedOrderLine(med);
    final isStatTarget =
        med.isEmergency || med.route.toLowerCase().contains('drip');
    _addMedLineToChart(formattedLine, forceStat: isStatTarget);
    _medSearchCtrl.clear();
    _medSearchFocus.unfocus();
    setState(() {});
  }

  void _addFreeTypeToActiveOrder() {
    final text = _freeTypeOrderCtrl.text.trim();
    if (text.isEmpty) return;
    _freeTypeOrderCtrl.clear();
    _addMedLineToChart(text);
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
          orderSet: syncedOrder,
        ),
      ),
    );
  }

  Widget _buildRespiratorySettingsBox(String currentO2) {
    final lower = currentO2.toLowerCase();
    final isCpap = lower.startsWith('cpap');
    final isBipap = lower.startsWith('bipap');
    final isMechVent = lower.startsWith('mechanical ventilator');

    if (!isCpap && !isBipap && !isMechVent) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ClinicalColors.normalGreen.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ClinicalColors.normalGreen.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCpap
                ? 'CPAP Settings (Single Continuous Pressure)'
                : isBipap
                    ? 'BiPAP Settings (Bilevel IPAP / EPAP)'
                    : 'Mechanical Ventilator Initial Settings',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: ClinicalColors.normalGreen,
            ),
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

  Widget _buildMedicationBankSearchAndChips() {
    if (_medBank.isEmpty) return const SizedBox.shrink();

    final pinnedQuickMeds = _medBank
        .where((m) => m.isEmergency || m.route.toLowerCase().contains('drip'))
        .take(6)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'From Medication Bank (${_medBank.length}):',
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
                    'Search Medication Bank (e.g., Ceftriaxone, Norepi)...',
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
                          med.route.toLowerCase().contains('drip');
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
                    width: 76,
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
                    width: 78,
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
                title: 'PRIMARY & SECONDARY SURVEY (PROGRESS NOTE)',
                accent: o.isEmergency
                    ? ClinicalColors.emergencyRed
                    : ClinicalColors.normalGreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Working Impression: ${o.workingImpression}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (o.coManagement.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('Co-Management: ${o.coManagement}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(height: 4),
                    Text('A (Airway): ${o.primarySurvey['airway'] ?? ''}'),
                    Text(
                        'B (Breathing): ${o.primarySurvey['breathing'] ?? ''}'),
                    Text(
                        'C (Circulation): ${o.primarySurvey['circulation'] ?? ''}'),
                    Text(
                        'D (Disability): ${o.primarySurvey['disability'] ?? ''}'),
                    Text('E (Exposure): ${o.primarySurvey['exposure'] ?? ''}'),
                    const Divider(height: 14),
                    Text(
                      'SAMPLE: S: ${o.secondarySurvey['symptoms'] ?? ''} | A: ${o.secondarySurvey['allergies'] ?? ''} | M: ${o.secondarySurvey['medications'] ?? ''} | P: ${o.secondarySurvey['past_history'] ?? ''}',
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
                            currentO2 == opt;
                        return FilterChip(
                          label:
                              Text(opt, style: const TextStyle(fontSize: 11.5)),
                          selected: selected,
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
              _MinimalSectionCard(
                title: 'MEDICATIONS & IV FLUIDS (MANUAL)',
                accent: ClinicalColors.emergencyRed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMedicationBankSearchAndChips(),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _freeTypeOrderCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Type custom order line & frequency...',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('STAT',
                              style: TextStyle(fontSize: 11.5)),
                          selected: _addAsStat,
                          onSelected: (_) => setState(() => _addAsStat = true),
                        ),
                        const SizedBox(width: 4),
                        ChoiceChip(
                          label: const Text('MAINT',
                              style: TextStyle(fontSize: 11.5)),
                          selected: !_addAsStat,
                          onSelected: (_) => setState(() => _addAsStat = false),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed: _addFreeTypeToActiveOrder,
                          child: const Text('+ Add'),
                        ),
                      ],
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: _isWeightBasedOrder,
                      onChanged: (v) =>
                          setState(() => _isWeightBasedOrder = v ?? false),
                      title: const Text(
                        'Scale by patient weight (kg)',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text('STAT / Emergency Medications:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: ClinicalColors.emergencyRed)),
                    ...o.statMedications.map((m) => Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('• ${w(m)}'),
                        )),
                    const SizedBox(height: 8),
                    const Text('IV Fluids & Maintenance Medications:',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: ClinicalColors.normalGreen)),
                    ...o.ivFluids.map((iv) => Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('• ${w(iv)}'),
                        )),
                    ...o.maintenanceMedications.map((m) => Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('• ${w(m)}'),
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
                    ...o.specialOrders.asMap().entries.map((entry) => ListTile(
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

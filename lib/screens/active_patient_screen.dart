import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../models/order_set_model.dart';
import '../models/saved_patient_order_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/local_db_service.dart';
import '../services/reference_rag_service.dart';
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

class _ActivePatientScreenState extends State<ActivePatientScreen> {
  final _facilityCtrl = TextEditingController(text: "DOCTOR'S ORDER");
  final _nameCtrl = TextEditingController();
  final _ageSexCtrl = TextEditingController();
  final _roomCtrl = TextEditingController(text: 'ER / CCU');
  final _weightCtrl = TextEditingController();
  late TextEditingController _dateTimeCtrl;

  final _doctorNameCtrl =
      TextEditingController(text: 'FREOMEL RYAN E. JANUTO, MD');
  final _licenseCtrl = TextEditingController(text: '145966');
  final _attendingEmCtrl = TextEditingController();

  final _customLabCtrl = TextEditingController();
  final _customRedSignCtrl = TextEditingController();
  final _coMgmtCtrl = TextEditingController();
  final _specialOrderFreeCtrl = TextEditingController();
  final _freeTypeOrderCtrl = TextEditingController();
  final _reassessmentCtrl = TextEditingController();

  late TextEditingController _informedDrCtrl;
  late TextEditingController _informedTimeCtrl;

  bool _addAsStat = true;
  bool _isWeightBasedOrder = false;
  List<String> _rememberedMeds = [];
  List<CustomMedication> _medBank = [];
  String _medSearchQuery = '';
  bool _aiFillingMed = false;
  String? _currentSavedPatientId;

  // Individualized WHO High-Risk Red Signs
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
    'Room Air (O2 ONLY if SpO2 < 94%)',
    'O2 via Nasal Cannula 2-4 LPM',
    'O2 via Face Mask 6-10 LPM',
    'O2 via NRBM 10-15 LPM',
    'CPAP / BiPAP',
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

  @override
  void initState() {
    super.initState();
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
    _loadRememberedMeds();
    _loadMedBank();
    _syncFromSavedPatientIfAny();
  }

  @override
  void didUpdateWidget(covariant ActivePatientScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.savedPatientOrder != oldWidget.savedPatientOrder ||
        widget.orderSet?.id != oldWidget.orderSet?.id) {
      _syncFromSavedPatientIfAny();
    }
  }

  Future<void> _loadMedBank() async {
    final bank = await LocalDbService.getMedications();
    if (mounted) setState(() => _medBank = bank);
  }

  Future<void> _loadRememberedMeds() async {
    final meds = await LocalDbService.getRememberedMedications();
    if (mounted) setState(() => _rememberedMeds = meds);
  }

  void _syncFromSavedPatientIfAny() {
    final s = widget.savedPatientOrder;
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
      _attendingEmCtrl.text = s.attendingEmPhysician;
    } else {
      _currentSavedPatientId = null;
      _dateTimeCtrl.text = DateFormat('MM/dd/yyyy HH:mm').format(DateTime.now());
    }
    _informedDrCtrl.text = widget.orderSet?.attendingInformedName ?? '';
    _informedTimeCtrl.text =
        (widget.orderSet?.attendingInformedTime ?? '').isEmpty
            ? DateFormat('HH:mm').format(DateTime.now())
            : widget.orderSet!.attendingInformedTime;
    _reassessmentCtrl.text = widget.orderSet?.reassessmentNote ?? '';
    _coMgmtCtrl.text = widget.orderSet?.coManagement ?? '';
  }

  Future<void> _loadPhysicianProfile() async {
    final prof = await LocalDbService.getPhysicianProfile();
    if (!mounted) return;
    if (widget.savedPatientOrder == null) {
      setState(() {
        _doctorNameCtrl.text =
            prof['doctor_name'] ?? 'FREOMEL RYAN E. JANUTO, MD';
        _licenseCtrl.text = prof['license_no'] ?? '145966';
        _attendingEmCtrl.text = prof['attending_em'] ?? '';
      });
    }
  }

  Future<void> _savePhysicianProfile() async {
    await LocalDbService.savePhysicianProfile(
      doctorName: _doctorNameCtrl.text.trim(),
      licenseNo: _licenseCtrl.text.trim(),
      attendingEm: _attendingEmCtrl.text.trim(),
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
      attendingEmPhysician: _attendingEmCtrl.text.trim(),
      orderSet: widget.orderSet!,
      savedAtIso: DateTime.now().toUtc().toIso8601String(),
    );

    await LocalDbService.savePatientOrder(record);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Saved Doctor's Order for $pName"),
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

  void _selectO2Checkbox(String item) {
    if (widget.orderSet == null) return;
    final updated = widget.orderSet!.copyWith();
    updated.nursing['o2_support'] = item;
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

  Future<void> _addMedLineToChart(String rawLine) async {
    if (widget.orderSet == null) return;
    String line = rawLine.trim();
    if (line.isEmpty) return;

    // If weight-based is ticked and user entered a numeric dose before mg/kg/dose or mg/kg/day,
    // convert into a dynamic `{WEIGHT*dose}` token so weight updates recalculate automatically.
    if (_isWeightBasedOrder && !line.contains('{WEIGHT*')) {
      final match = RegExp(r'(\d+(?:\.\d+)?)\s*(mg/kg/dose|mg/kg/day|mcg/kg/min)',
              caseSensitive: false)
          .firstMatch(line);
      if (match != null) {
        final factor = match.group(1)!;
        line = line.replaceFirst(match.group(1)!, '{WEIGHT*$factor}');
      }
    }

    await LocalDbService.rememberMedicationLine(line);
    await _loadRememberedMeds();

    final updated = widget.orderSet!.copyWith();
    if (_addAsStat) {
      updated.statMedications.add(line);
    } else {
      updated.maintenanceMedications.add(line);
    }
    widget.onOrderUpdated(updated);
  }

  void _addFreeTypeToActiveOrder() async {
    final text = _freeTypeOrderCtrl.text.trim();
    if (text.isEmpty) return;
    _freeTypeOrderCtrl.clear();
    await _addMedLineToChart(text);
  }

  void _syncOrderFields({bool? checked}) {
    if (widget.orderSet == null) return;
    final isChecked = checked ?? widget.orderSet!.attendingInformedChecked;
    widget.onOrderUpdated(
      widget.orderSet!.copyWith(
        coManagement: _coMgmtCtrl.text.trim(),
        attendingInformedChecked: isChecked,
        attendingInformedName: _informedDrCtrl.text.trim(),
        attendingInformedTime: _informedTimeCtrl.text.trim(),
        reassessmentNote: _reassessmentCtrl.text.trim(),
      ),
    );
  }

  Future<void> _runWeightAndRenalRecheck() async {
    if (widget.orderSet == null) return;
    if (_weightKg == null || _weightKg! <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Weight (kg) is missing or invalid — enter weight to recheck weight-based doses.'),
          backgroundColor: ClinicalColors.emergencyRed,
        ),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('gemini_api_key') ?? '';
    final guidance = await ReferenceRagService.suggestWeightAndRenalAdjustments(
      orderSet: widget.orderSet!,
      weightKg: _weightKg,
      ageSex: _ageSexCtrl.text.trim(),
      geminiApiKey: key,
    );

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Weight & eGFR / Renal Recheck'),
        content: SingleChildScrollView(
          child: Text('• $guidance', style: const TextStyle(fontSize: 13)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            onPressed: () {
              final updated = widget.orderSet!.copyWith();
              updated.specialOrders.add('Recheck Note: $guidance');
              widget.onOrderUpdated(updated);
              Navigator.pop(ctx);
            },
            child: const Text('Append to Special Orders'),
          ),
        ],
      ),
    );
  }

  void _openPdfPreview() async {
    if (widget.orderSet == null) return;
    final syncedOrder = widget.orderSet!.copyWith(
      coManagement: _coMgmtCtrl.text.trim(),
      attendingInformedName: _informedDrCtrl.text.trim(),
      attendingInformedTime: _informedTimeCtrl.text.trim(),
      reassessmentNote: _reassessmentCtrl.text.trim(),
    );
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
          dateTimeStr: _dateTimeCtrl.text.trim(),
          doctorName: _doctorNameCtrl.text.trim(),
          licenseNo: _licenseCtrl.text.trim(),
          attendingEmPhysician: _attendingEmCtrl.text.trim(),
          orderSet: syncedOrder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.orderSet;
    if (o == null) {
      return const Center(
          child: Text("Select or create a Doctor's Order first."));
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
                    width: 80,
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
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _roomCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Room / Disposition',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: ['ER', 'Ward', 'ICU', 'OR', 'DR'].map((loc) {
                            return InkWell(
                              onTap: () => setState(() => _roomCtrl.text = loc),
                              child: Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(loc,
                                    style: const TextStyle(fontSize: 10)),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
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
                      controller: _attendingEmCtrl,
                      onChanged: (_) => _savePhysicianProfile(),
                      decoration: const InputDecoration(
                        labelText: 'Attending EM Physician',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _coMgmtCtrl,
                onChanged: (_) => _syncOrderFields(),
                decoration: const InputDecoration(
                  labelText: 'Co-management (Physician name, then service)',
                  hintText: 'e.g., Dr. Santos — Cardiology / Nephrology',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final edited = await Navigator.push<DoctorOrderSet>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ManualOrderBuilderScreen(initialOrderSet: o),
                        ),
                      );
                      if (edited != null) widget.onOrderUpdated(edited);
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
                  OutlinedButton.icon(
                    onPressed: _runWeightAndRenalRecheck,
                    icon: const Icon(Icons.fact_check_outlined, size: 17),
                    label: const Text('Recheck Wt & eGFR'),
                  ),
                  const SizedBox(width: 8),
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
              // Individualized High-Risk Red Signs Checkboxes + Custom Encoder
              _MinimalSectionCard(
                title: 'HIGH-RISK RED SIGNS (INDIVIDUALIZED + ENCODE CUSTOM)',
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
                          label: Text(sign, style: const TextStyle(fontSize: 11)),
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
                              hintText: 'Encode custom high-risk sign...',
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
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(height: 4),
                    Text('A (Airway): ${o.primarySurvey['airway'] ?? ''}'),
                    Text('B (Breathing): ${o.primarySurvey['breathing'] ?? ''}'),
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
                title: 'O2 SUPPORT & VITALS MONITORING (Tap Checkboxes)',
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
                        final selected = currentO2 == opt;
                        return FilterChip(
                          label:
                              Text(opt, style: const TextStyle(fontSize: 11.5)),
                          selected: selected,
                          onSelected: (_) => _selectO2Checkbox(opt),
                        );
                      }).toList(),
                    ),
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
                title: 'LABORATORY & IMAGING (Add Custom or Tap to Remove)',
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
                              hintText:
                                  'Add lab or imaging (e.g., Serum Lipase, 2D-Echo)...',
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

              // Medications with Remembered Autofill & Weight-Based Option
              _MinimalSectionCard(
                title: 'MEDICATIONS & IV FLUIDS (AUTOFILL + WEIGHT-BASED)',
                accent: ClinicalColors.emergencyRed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_rememberedMeds.isNotEmpty) ...[
                      const Text('Autofill Previously Encoded Medications:',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 11.5)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: _rememberedMeds.take(10).map((rem) {
                          return ActionChip(
                            label: Text('Autofill: ${w(rem)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11)),
                            onPressed: () => _addMedLineToChart(rem),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
                                controller: _freeTypeOrderCtrl,
                                onChanged: (val) =>
                                    setState(() => _medSearchQuery = val.trim().toLowerCase()),
                                decoration: InputDecoration(
                                  hintText:
                                      'Type generic name to search bank or enter dose & frequency...',
                                  isDense: true,
                                  suffixIcon: _aiFillingMed
                                      ? const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          ),
                                        )
                                      : IconButton(
                                          tooltip:
                                              'AI Autofill from Reference Vault',
                                          icon: const Icon(Icons.auto_awesome,
                                              size: 18),
                                          onPressed: () async {
                                            final q =
                                                _freeTypeOrderCtrl.text.trim();
                                            if (q.isEmpty) return;
                                            setState(
                                                () => _aiFillingMed = true);
                                            final prefs =
                                                await SharedPreferences
                                                    .getInstance();
                                            final key =
                                                prefs.getString('gemini_api_key') ??
                                                    '';
                                            final res =
                                                await ReferenceRagService
                                                    .draftMedicationFromVaultWithStatus(
                                              geminiApiKey: key,
                                              genericOrQuery: q,
                                            );
                                            final drafted = res['medication']
                                                as CustomMedication?;
                                            final msg =
                                                (res['message'] as String?) ??
                                                    '';
                                            if (!mounted) return;
                                            setState(
                                                () => _aiFillingMed = false);
                                            if (drafted != null) {
                                              final brandPart = drafted
                                                      .brandName
                                                      .trim()
                                                      .isEmpty
                                                  ? ''
                                                  : ' (${drafted.brandName.trim()})';
                                              _freeTypeOrderCtrl.text =
                                                  '${drafted.genericName}$brandPart: ${drafted.doseValue} ${drafted.doseUnit} ${drafted.frequency}';
                                            }
                                            if (msg.isNotEmpty && mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(msg),
                                                  backgroundColor:
                                                      drafted != null
                                                          ? ClinicalColors
                                                              .normalGreen
                                                          : ClinicalColors
                                                              .emergencyRed,
                                                ),
                                              );
                                            }
                                          },
                                        ),
                                ),
                              ),
                              if (_medSearchQuery.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: _medBank
                                      .where((m) =>
                                          m.genericName
                                              .toLowerCase()
                                              .contains(_medSearchQuery) ||
                                          m.brandName
                                              .toLowerCase()
                                              .contains(_medSearchQuery))
                                      .take(5)
                                      .map((m) {
                                    final bText = m.brandName.trim().isEmpty
                                        ? ''
                                        : ' (${m.brandName.trim()})';
                                    final filled =
                                        '${m.genericName}$bText: ${m.doseValue} ${m.doseUnit} ${m.frequency}';
                                    return ActionChip(
                                      label: Text(
                                        'Bank: ${m.genericName}$bText (${m.doseValue} ${m.doseUnit})',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _freeTypeOrderCtrl.text = filled;
                                          _medSearchQuery = '';
                                        });
                                      },
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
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
                        'Weight-based medication (auto-scales with patient weight in kg)',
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
                              hintText:
                                  'Type special orders, procedures, or apprisal notes here...',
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
                        labelText:
                            'Reassessment / Repeat Vitals & Clinical Response',
                        hintText:
                            'e.g., Repeat BP 124/78, HR 82, SpO2 98% on NC 3 LPM, pain 2/10...',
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

              // Only writes to printed/previewed chart if ticked:
              // "Attending Physician Dr. (Name) informed at (Time)"
              _MinimalSectionCard(
                title: 'ATTENDING PHYSICIAN NOTIFICATION (END OF ORDER)',
                accent: ClinicalColors.normalGreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                      subtitle: const Text(
                        "Written onto the Doctor's Order chart only when ticked",
                        style: TextStyle(fontSize: 11),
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
                              hintText: 'e.g., Santos',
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
                              hintText: 'HH:mm',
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

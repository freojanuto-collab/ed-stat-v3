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
  late TextEditingController _roomCtrl;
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

  final List<String> _roomOptions = [
    'ER',
    'CCU',
    'ICU',
    'Ward',
    'OR',
    'DR',
    'Observation',
  ];

  final List<String> _dispositionOptions = [
    'Admit',
    'Transfer',
    'Discharge',
    'HAMA',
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
    _roomCtrl = TextEditingController(
        text: (o?.admission['room'] ?? '').isNotEmpty
            ? o!.admission['room']!
            : 'ER');
    final existingDisp = o?.admission['disposition'] ?? '';
    _dispositionCtrl = TextEditingController(
        text: _dispositionOptions.contains(existingDisp)
            ? existingDisp
            : (existingDisp.isEmpty ? 'Admit' : existingDisp));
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
    _roomCtrl.dispose();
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
          '${med.genericName.trim().toLowerCase()}|${med.doseValue}|${med.doseUnit.trim().toLowerCase()}|${med.route.trim().toLowerCase()}';
      if (seen.add(key)) {
        deduplicated.add(med);
      }
    }

    setState(() => _medBank = deduplicated);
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

  String _formatDoseBadge(CustomMedication med) {
    final cleanDose = _cleanNumber(med.doseValue);
    if (med.doseUnit == 'mg/dose' || med.doseUnit == 'g/dose') {
      return '$cleanDose ${med.doseUnit.replaceAll('/dose', '')}';
    }
    return '$cleanDose ${med.doseUnit}';
  }

  void _selectMedicationFromBank(CustomMedication med) {
    final doseDisplay = _formatDoseBadge(med);
    final routeText = med.route.trim();
    final isInfusion = routeText.toLowerCase().contains('infusion');
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';

    final String line;
    if (isInfusion) {
      final duration = _extractInfusionDuration(med);
      line =
          '${med.genericName}: $doseDisplay IV as an infusion to run for $duration$freqPart'
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
    } else {
      line = '${med.genericName}: $doseDisplay $routeText$freqPart'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    if (med.isEmergency || routeText.toLowerCase().contains('drip')) {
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
        ? 'Custom Doctors Order'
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
        'exposure': _exposureCtrl.text,
      },
      secondarySurvey: {
        'symptoms': _sympCtrl.text,
        'allergies': _allergyCtrl.text,
        'medications': _medsHistCtrl.text,
        'past_history': _pmhCtrl.text,
        'last_meal': _lastMealCtrl.text,
        'events': _eventsCtrl.text,
      },
      workingImpression: _impressionCtrl.text,
      admission: {
        'consent':
            'Patient seen and examined, please secure consent for admission and care.',
        'service': _serviceCtrl.text,
        'room': _roomCtrl.text.trim(),
        'disposition': _dispositionCtrl.text.trim(),
        'diet': _dietCtrl.text,
        'activity': _activityCtrl.text,
      },
      nursing: {
        'o2_support': _o2Ctrl.text,
        'vitals': _vitalsCtrl.text,
        'neuro_vs': 'Q1 hr',
        'io_monitoring': 'Qshift',
      },
      ivFluids: _ivCtrl.text
          .split('\n')
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      labsSelected: _selectedLabs.toList(),
      statMedications: _statMedsCtrl.text
          .split('\n')
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      maintenanceMedications: _maintMedsCtrl.text
          .split('\n')
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      specialOrders: _specialCtrl.text
          .split('\n')
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      wof: _wofCtrl.text,
      referrals: _referCtrl.text,
    );
    Navigator.pop(context, result);
  }

  Widget _buildMedicationBankSelector() {
    if (_medBank.isEmpty) return const SizedBox.shrink();

    final quickPickMeds = _medBank
        .where((m) =>
            m.isEmergency || m.route.trim().toLowerCase().contains('drip'))
        .take(6)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RawAutocomplete<CustomMedication>(
          textEditingController: _medSearchCtrl,
          focusNode: _medSearchFocus,
          displayStringForOption: (med) => med.genericName,
          optionsBuilder: (TextEditingValue textEditingValue) {
            final query = textEditingValue.text.trim().toLowerCase();
            if (query.isEmpty) {
              return const Iterable<CustomMedication>.empty();
            }
            return _medBank.where((med) =>
                med.genericName.toLowerCase().contains(query) ||
                med.route.toLowerCase().contains(query) ||
                med.frequency.toLowerCase().contains(query) ||
                _formatDoseBadge(med).toLowerCase().contains(query));
          },
          onSelected: _selectMedicationFromBank,
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            return TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText:
                    'Search Medication Bank (${_medBank.length} loaded)...',
                hintText:
                    'Type drug name, dose, or route (e.g., Ceftriaxone, IV Push, Drip)',
                prefixIcon: const Icon(Icons.search, size: 20),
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
                          med.route.trim().toLowerCase().contains('drip');
                      final targetLabel = isStat ? 'STAT' : 'Maint';
                      return ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text(
                          med.genericName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '${_formatDoseBadge(med)} • ${med.route} • ${med.frequency}',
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
                            '+ $targetLabel',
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
        if (quickPickMeds.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: quickPickMeds.map((med) {
              return ActionChip(
                label: Text(
                  '+ ${med.genericName}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                onPressed: () => _selectMedicationFromBank(med),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manual Doctors Order Builder'),
        actions: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ClinicalColors.normalGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: _save,
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Save Order'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'Order Title / Diagnosis'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Acuity: ',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Emergency'),
                selected: _isEmergency,
                onSelected: (_) => setState(() => _isEmergency = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Routine / Ward'),
                selected: !_isEmergency,
                onSelected: (_) => setState(() => _isEmergency = false),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '1. PRIMARY SURVEY (ABCDE)',
            accent: ClinicalColors.normalGreen,
            children: [
              _CheckboxGroupWithTextField(
                label: 'A — Airway',
                options: _airwayOptions,
                controller: _airwayCtrl,
              ),
              const Divider(height: 18),
              _CheckboxGroupWithTextField(
                label: 'B — Breathing',
                options: _breathingOptions,
                controller: _breathingCtrl,
              ),
              const Divider(height: 18),
              _CheckboxGroupWithTextField(
                label: 'C — Circulation',
                options: _circOptions,
                controller: _circCtrl,
              ),
              const Divider(height: 18),
              _CheckboxGroupWithTextField(
                label: 'D — Disability (GCS, Pupils, CBG)',
                options: _disabilityOptions,
                controller: _disabilityCtrl,
              ),
              const Divider(height: 18),
              TextField(
                controller: _exposureCtrl,
                decoration: const InputDecoration(
                  labelText: 'E — Exposure & Focused Physical Exam',
                  isDense: true,
                ),
              ),
            ],
          ),
          _SectionCard(
            title: '2. SECONDARY SURVEY (SAMPLE) & IMPRESSION',
            accent: ClinicalColors.normalGreen,
            children: [
              TextField(
                controller: _impressionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Working Impression / Diagnosis',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: _sympCtrl,
                  decoration:
                      const InputDecoration(labelText: 'S — Symptoms')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _allergyCtrl,
                          decoration:
                              const InputDecoration(labelText: 'A — Allergies'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: _lastMealCtrl,
                          decoration: const InputDecoration(
                              labelText: 'L — Last Meal'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: _medsHistCtrl,
                  decoration: const InputDecoration(
                      labelText: 'M — Home Medications')),
              const SizedBox(height: 8),
              TextField(
                  controller: _pmhCtrl,
                  decoration: const InputDecoration(
                      labelText: 'P — Past Medical History')),
              const SizedBox(height: 8),
              TextField(
                  controller: _eventsCtrl,
                  decoration: const InputDecoration(labelText: 'E — Events')),
            ],
          ),
          _SectionCard(
            title: '3. O2 SUPPORT, MONITORING, DIET & ACTIVITY',
            accent: ClinicalColors.normalGreen,
            children: [
              _CheckboxGroupWithTextField(
                label: 'O2 Support',
                options: _o2Options,
                controller: _o2Ctrl,
              ),
              const Divider(height: 18),
              _CheckboxGroupWithTextField(
                label: 'Vitals & I&O Monitoring',
                options: _monitoringOptions,
                controller: _vitalsCtrl,
              ),
              const Divider(height: 18),
              _CheckboxGroupWithTextField(
                label: 'Diet',
                options: _dietOptions,
                controller: _dietCtrl,
              ),
              const Divider(height: 18),
              _CheckboxGroupWithTextField(
                label: 'Activity',
                options: _activityOptions,
                controller: _activityCtrl,
              ),
              const Divider(height: 18),
              TextField(
                  controller: _serviceCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Admitting Service')),
              const SizedBox(height: 12),
              _SingleSelectChipsWithTextField(
                label: 'Room / Unit',
                options: _roomOptions,
                controller: _roomCtrl,
                hintText: 'Select unit or type specific room/bed (e.g., ER / CCU)...',
              ),
              const Divider(height: 18),
              _SingleSelectChipsWithTextField(
                label: 'Disposition',
                options: _dispositionOptions,
                controller: _dispositionCtrl,
                hintText: 'Select disposition (Admit, Transfer, Discharge, HAMA)...',
              ),
            ],
          ),
          _SectionCard(
            title: '4. LABORATORY & IMAGING',
            accent: ClinicalColors.normalGreen,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualLabCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Add Custom Lab / Imaging',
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
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: {..._availableLabs, ..._selectedLabs}.map((lab) {
                  final active = _selectedLabs.contains(lab);
                  return FilterChip(
                    label: Text(lab, style: const TextStyle(fontSize: 11.5)),
                    selected: active,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedLabs.add(lab);
                        } else {
                          _selectedLabs.remove(lab);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          _SectionCard(
            title: '5. MEDICATIONS & IV FLUIDS',
            accent: ClinicalColors.emergencyRed,
            children: [
              _buildMedicationBankSelector(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _quickFreeTypeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Free-Type Order Line...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: _quickTargetSection,
                      isDense: true,
                      items: [
                        'STAT Medications',
                        'Maintenance Medications',
                        'IV Fluids',
                        'Special Orders',
                      ]
                          .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s,
                                  style: const TextStyle(fontSize: 11))))
                          .toList(),
                      onChanged: (v) => setState(() =>
                          _quickTargetSection = v ?? 'STAT Medications'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _insertFreeTypedOrder,
                    child: const Text('+ Add'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _statMedsCtrl,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'STAT Medications'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _ivCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'IV Fluids'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _maintMedsCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Maintenance / PRN Medications'),
              ),
            ],
          ),
          _SectionCard(
            title: '6. SPECIAL ORDERS',
            accent: ClinicalColors.inkPrimary,
            children: [
              TextField(
                controller: _specialCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Special Orders',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _wofCtrl,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Watch Out For (WOF)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _referCtrl,
                decoration: const InputDecoration(labelText: 'Referrals'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SingleSelectChipsWithTextField extends StatefulWidget {
  final String label;
  final List<String> options;
  final TextEditingController controller;
  final String hintText;

  const _SingleSelectChipsWithTextField({
    required this.label,
    required this.options,
    required this.controller,
    required this.hintText,
  });

  @override
  State<_SingleSelectChipsWithTextField> createState() =>
      _SingleSelectChipsWithTextFieldState();
}

class _SingleSelectChipsWithTextFieldState
    extends State<_SingleSelectChipsWithTextField> {
  @override
  Widget build(BuildContext context) {
    final currentLower = widget.controller.text.trim().toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: widget.options.map((opt) {
            final isSelected = currentLower == opt.toLowerCase();
            return ChoiceChip(
              label: Text(opt, style: const TextStyle(fontSize: 11.5)),
              selected: isSelected,
              selectedColor: ClinicalColors.normalGreen.withOpacity(0.16),
              onSelected: (_) {
                setState(() {
                  widget.controller.text = opt;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: widget.hintText,
            isDense: true,
          ),
        ),
      ],
    );
  }
}

class _CheckboxGroupWithTextField extends StatefulWidget {
  final String label;
  final List<String> options;
  final TextEditingController controller;

  const _CheckboxGroupWithTextField({
    required this.label,
    required this.options,
    required this.controller,
  });

  @override
  State<_CheckboxGroupWithTextField> createState() =>
      _CheckboxGroupWithTextFieldState();
}

class _CheckboxGroupWithTextFieldState
    extends State<_CheckboxGroupWithTextField> {
  void _toggleOption(String option, bool checked) {
    final parts = widget.controller.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (checked) {
      if (!parts.any((p) => p.toLowerCase() == option.toLowerCase())) {
        parts.add(option);
      }
    } else {
      parts.removeWhere((p) => p.toLowerCase() == option.toLowerCase());
    }

    setState(() {
      widget.controller.text = parts.join(', ');
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentTextLower = widget.controller.text.toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: widget.options.map((opt) {
            final isChecked = currentTextLower.contains(opt.toLowerCase());
            return FilterChip(
              label: Text(opt, style: const TextStyle(fontSize: 11.5)),
              selected: isChecked,
              checkmarkColor: ClinicalColors.normalGreen,
              selectedColor: ClinicalColors.normalGreen.withOpacity(0.14),
              onSelected: (val) => _toggleOption(opt, val),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Selected items appear here — edit or add specifics...',
            isDense: true,
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Color accent;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.accent,
    required this.children,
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
                  child: Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: accent)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}

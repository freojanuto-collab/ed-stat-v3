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
  String _quickTargetSection = 'STAT Medications';

  List<CustomMedication> _refMeds = [];
  bool _isEmergency = true;

  // One-tap multi-select checkbox options (sync directly with editable text fields)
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
    _loadReferenceMeds();
    final o = widget.initialOrderSet;
    _isEmergency = o?.isEmergency ?? true;
    _titleCtrl = TextEditingController(text: o?.title ?? '');
    _airwayCtrl = TextEditingController(
        text: o?.primarySurvey['airway'] ?? 'Patent, self-maintained, No stridor or secretions');
    _breathingCtrl = TextEditingController(
        text: o?.primarySurvey['breathing'] ?? 'Symmetrical chest expansion, Clear breath sounds, SpO2 >= 95% on Room Air');
    _circCtrl = TextEditingController(
        text: o?.primarySurvey['circulation'] ?? 'Normotensive, Regular rhythm, Strong peripheral pulses, CRT < 2s');
    _disabilityCtrl = TextEditingController(
        text: o?.primarySurvey['disability'] ?? 'GCS 15 (E4V5M6), Pupils 2-3mm EBRTL, No focal neuro deficit');
    _exposureCtrl = TextEditingController(
        text: o?.primarySurvey['exposure'] ?? 'No acute trauma or active bleeding noted');
    _sympCtrl = TextEditingController(text: o?.secondarySurvey['symptoms'] ?? '');
    _allergyCtrl = TextEditingController(text: o?.secondarySurvey['allergies'] ?? 'NKDA');
    _medsHistCtrl = TextEditingController(text: o?.secondarySurvey['medications'] ?? '');
    _pmhCtrl = TextEditingController(text: o?.secondarySurvey['past_history'] ?? '');
    _lastMealCtrl = TextEditingController(text: o?.secondarySurvey['last_meal'] ?? '');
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
    _selectedLabs = Set<String>.from(
        o?.labsSelected ?? ['CBC, PLATELET COUNT', '12 ECG']);
  }

  Future<void> _loadReferenceMeds() async {
    final list = await LocalDbService.getMedications();
    if (mounted) setState(() => _refMeds = list);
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
    final result = DoctorOrderSet(
      id: widget.initialOrderSet?.id ?? const Uuid().v4(),
      title: _titleCtrl.text.trim().isEmpty
          ? (_impressionCtrl.text.trim().isEmpty
              ? "Custom Doctor's Order"
              : _impressionCtrl.text.trim())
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
        'disposition': _dispositionCtrl.text,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Assessment & Doctor's Order Builder"),
        actions: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ClinicalColors.normalGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: _save,
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Apply to Chart'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'Template / Case Title'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Acuity: ', style: TextStyle(fontWeight: FontWeight.w600)),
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
            title: '1. PRIMARY SURVEY (ABCDE) — Tick Checkboxes or Type Custom',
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
                  decoration: const InputDecoration(labelText: 'S — Chief Complaint & Symptoms')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _allergyCtrl,
                          decoration: const InputDecoration(labelText: 'A — Allergies'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: _lastMealCtrl,
                          decoration: const InputDecoration(labelText: 'L — Last Meal'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: _medsHistCtrl,
                  decoration: const InputDecoration(labelText: 'M — Home Medications')),
              const SizedBox(height: 8),
              TextField(
                  controller: _pmhCtrl,
                  decoration: const InputDecoration(labelText: 'P — Past Medical History')),
              const SizedBox(height: 8),
              TextField(
                  controller: _eventsCtrl,
                  decoration: const InputDecoration(labelText: 'E — Events Leading to ER Visit')),
            ],
          ),

          _SectionCard(
            title: '3. O2 SUPPORT, MONITORING, DIET & ACTIVITY CHECKBOXES',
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
                  decoration: const InputDecoration(labelText: 'Admitting Service')),
              const SizedBox(height: 8),
              _CheckboxGroupWithTextField(
                label: 'Room / Disposition (Tick or Manual Input)',
                options: const [
                  'ER',
                  'Ward',
                  'ICU',
                  'OR',
                  'DR',
                  'Observation',
                  'Transfer',
                ],
                controller: _dispositionCtrl,
              ),
            ],
          ),

          _SectionCard(
            title: '4. LABORATORY & IMAGING (Checkboxes + Manual Add)',
            accent: ClinicalColors.normalGreen,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualLabCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Add Custom Lab / Imaging',
                        hintText: 'e.g., Serum Lipase, 2D-Echo with Doppler',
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
              if (_refMeds.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _refMeds.map((med) {
                    return ActionChip(
                      label: Text('+ ${med.genericName}',
                          style: const TextStyle(fontSize: 11.5)),
                      onPressed: () {
                        final line =
                            '${med.genericName} (${med.brandName}): ${med.notes}';
                        if (med.isEmergency || med.route == 'Continuous Drip') {
                          _appendLineToController(_statMedsCtrl, line);
                        } else {
                          _appendLineToController(_maintMedsCtrl, line);
                        }
                      },
                    );
                  }).toList(),
                ),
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
                              child: Text(s, style: const TextStyle(fontSize: 11))))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _quickTargetSection = v ?? 'STAT Medications'),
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
                decoration: const InputDecoration(labelText: 'Maintenance / PRN Medications'),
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
                  labelText: 'Special Orders (Free Type)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _wofCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Watch Out For (WOF)'),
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

/// Interactive multi-select checkbox group that automatically syncs checked items
/// into an editable text field so the physician can combine options + type custom values.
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
          decoration: InputDecoration(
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

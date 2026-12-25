import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class WhoSurveysSection extends StatelessWidget {
  final TextEditingController airwayCtrl;
  final TextEditingController breathingCtrl;
  final TextEditingController circulationCtrl;
  final TextEditingController disabilityCtrl;
  final TextEditingController exposureCtrl;

  final Set<String> selectedWhoChecks;
  final ValueChanged<String> onToggleWhoCheck;

  final int gcsEye;
  final int gcsVerbal;
  final int gcsMotor;
  final bool gcsQualified;
  final void Function({int? eye, int? verbal, int? motor, bool? qualified})
      onGcsChanged;

  final TextEditingController headToToeAbnormalCtrl;
  final Set<String> normalSystems;
  final ValueChanged<String> onToggleNormalSystem;
  final VoidCallback onChanged;

  const WhoSurveysSection({
    super.key,
    required this.airwayCtrl,
    required this.breathingCtrl,
    required this.circulationCtrl,
    required this.disabilityCtrl,
    required this.exposureCtrl,
    required this.selectedWhoChecks,
    required this.onToggleWhoCheck,
    required this.gcsEye,
    required this.gcsVerbal,
    required this.gcsMotor,
    required this.gcsQualified,
    required this.onGcsChanged,
    required this.headToToeAbnormalCtrl,
    required this.normalSystems,
    required this.onToggleNormalSystem,
    required this.onChanged,
  });

  static const Map<String, List<String>> _whoByLetter = {
    'A': [
      'Airway patent',
      'Threatened/obstructed airway',
      'Airway adjunct/ETT in place',
    ],
    'B': [
      'Normal breathing & effort',
      'Respiratory distress/tachypnea',
      'Abnormal breath sounds/SpO2 <94%',
    ],
    'C': [
      'Normal pulses & perfusion',
      'Shock/poor perfusion',
      'Active external bleeding',
    ],
    'D': [
      'Alert (A)',
      'Voice (V)',
      'Pain (P)',
      'Unresponsive (U)',
      'Focal deficit/seizure',
    ],
    'E': [
      'Exposed & temperature controlled',
      'Hypothermia/fever noted',
    ],
  };

  static const List<(String, String)> _systems = [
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

  Widget _letterBlock(String letter, String label, TextEditingController ctrl) {
    final checks = _whoByLetter[letter] ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: ctrl,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              labelText: '$letter — $label',
              isDense: true,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: checks.map((item) {
              final active = selectedWhoChecks.contains(item);
              return FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text(item, style: const TextStyle(fontSize: 11)),
                selected: active,
                selectedColor: ClinicalColors.normalGreen.withOpacity(0.16),
                onSelected: (_) => onToggleWhoCheck(item),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalGcs = gcsEye + gcsVerbal + gcsMotor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WHO Primary Survey Triage Ticks + Free Text',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        const SizedBox(height: 6),
        _letterBlock('A', 'Airway', airwayCtrl),
        _letterBlock('B', 'Breathing', breathingCtrl),
        _letterBlock('C', 'Circulation', circulationCtrl),
        _letterBlock('D', 'Disability', disabilityCtrl),
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(8),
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
                    'GCS: $totalGcs/15${gcsQualified ? " (Qualified*)" : ""}',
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
                    selected: gcsQualified,
                    onSelected: (v) => onGcsChanged(qualified: v),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: gcsEye,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Eye (E)',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 4, child: Text('4 - Spont')),
                        DropdownMenuItem(value: 3, child: Text('3 - Voice')),
                        DropdownMenuItem(value: 2, child: Text('2 - Pain')),
                        DropdownMenuItem(value: 1, child: Text('1 - None')),
                      ],
                      onChanged: (v) => onGcsChanged(eye: v),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: gcsVerbal,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Verbal (V)',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 5, child: Text('5 - Oriented')),
                        DropdownMenuItem(value: 4, child: Text('4 - Confused')),
                        DropdownMenuItem(value: 3, child: Text('3 - Words')),
                        DropdownMenuItem(value: 2, child: Text('2 - Sounds')),
                        DropdownMenuItem(value: 1, child: Text('1 - None')),
                      ],
                      onChanged: (v) => onGcsChanged(verbal: v),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: gcsMotor,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Motor (M)',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 6, child: Text('6 - Obeys')),
                        DropdownMenuItem(value: 5, child: Text('5 - Localize')),
                        DropdownMenuItem(value: 4, child: Text('4 - Withdraw')),
                        DropdownMenuItem(value: 3, child: Text('3 - Flexion')),
                        DropdownMenuItem(value: 2, child: Text('2 - Extens')),
                        DropdownMenuItem(value: 1, child: Text('1 - None')),
                      ],
                      onChanged: (v) => onGcsChanged(motor: v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        _letterBlock('E', 'Exposure', exposureCtrl),
        const Divider(height: 16),
        const Text(
          'Head-to-Toe Assessment (after SAMPLE)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tick systems confirmed normal on exam; record deficits, side (L/R), or trauma details below.',
          style: TextStyle(fontSize: 11, color: Colors.black54),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: _systems.map((entry) {
            final (key, label) = entry;
            final checked = normalSystems.contains(key);
            return FilterChip(
              visualDensity: VisualDensity.compact,
              label: Text('$label (N)', style: const TextStyle(fontSize: 11)),
              selected: checked,
              selectedColor: ClinicalColors.normalGreen.withOpacity(0.16),
              onSelected: (_) => onToggleNormalSystem(key),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: headToToeAbnormalCtrl,
          maxLines: 3,
          onChanged: (_) => onChanged(),
          decoration: const InputDecoration(
            labelText: 'Abnormal / Positive Head-to-Toe Findings (specify L/R)',
            isDense: true,
          ),
        ),
      ],
    );
  }
}

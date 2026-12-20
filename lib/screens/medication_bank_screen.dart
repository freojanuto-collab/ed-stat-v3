String _extractOverrideTag(String rawNotes) {
  for (final seg in rawNotes.split('|')) {
    final s = seg.trim();
    if (s.toLowerCase().startsWith('pdf_override:')) {
      return s.substring('pdf_override:'.length).trim();
    }
  }
  return '';
}

String _extractHoldTag(String rawNotes) {
  for (final seg in rawNotes.split('|')) {
    final s = seg.trim();
    if (s.toLowerCase().startsWith('hold:')) {
      return s.substring('hold:'.length).trim();
    }
  }
  return '';
}

String _mergeNotesWithOverride(String rawNotes, String overrideLine) {
  final parts = rawNotes
      .split('|')
      .map((s) => s.trim())
      .where(
        (s) => s.isNotEmpty && !s.toLowerCase().startsWith('pdf_override:'),
      )
      .toList();

  final trimmed = overrideLine.trim();
  if (trimmed.isNotEmpty) {
    parts.add('pdf_override:$trimmed');
  }
  return parts.join(' | ');
}

// Inside your Add/Edit Medication modal, mount right below Notes / Dilution Instructions:
MedOrderPreviewCard(
  genericName: _genericCtrl.text,
  brandName: _brandCtrl.text,
  isStat: _isStat,
  route: _routeCtrl.text,
  doseValue: _doseCtrl.text,
  doseUnit: _doseUnit,
  bagDrug: _bagDrugCtrl.text,
  bagVol: _bagVolCtrl.text,
  diluent: _diluent,
  infusionDuration: _durationCtrl.text,
  frequency: _frequencyCtrl.text,
  holdNote: _extractHoldTag(_notesCtrl.text),
  overrideCtrl: _orderOverrideCtrl,
  onOverrideChanged: (_) => setState(() {}),
  onResetOverride: () {
    setState(() {
      _orderOverrideCtrl.clear();
    });
  },
)
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class MedOrderPreviewCard extends StatelessWidget {
  final String genericName;
  final String brandName;
  final bool isStat;
  final String route;
  final String doseValue;
  final String doseUnit;
  final String bagDrug;
  final String bagVol;
  final String diluent;
  final String infusionDuration;
  final String frequency;
  final String holdNote;
  final TextEditingController overrideCtrl;
  final VoidCallback onResetOverride;
  final ValueChanged<String>? onOverrideChanged;

  const MedOrderPreviewCard({
    super.key,
    required this.genericName,
    required this.brandName,
    required this.isStat,
    required this.route,
    required this.doseValue,
    required this.doseUnit,
    this.bagDrug = '',
    this.bagVol = '',
    this.diluent = '',
    required this.infusionDuration,
    required this.frequency,
    required this.holdNote,
    required this.overrideCtrl,
    required this.onResetOverride,
    this.onOverrideChanged,
  });

  String buildAutoOrderLine() {
    final g = genericName.trim();
    final b = brandName.trim();
    final name = b.isEmpty ? (g.isEmpty ? 'Medication' : g) : '$g ($b)';
    final unitLower = doseUnit.trim().toLowerCase();
    final routeLower = route.trim().toLowerCase();
    final cleanDose = doseValue.trim().isEmpty ? '___' : doseValue.trim();
    final holdSuffix =
        holdNote.trim().isEmpty ? '' : '; Hold ${holdNote.trim()}';
    final statSuffix = isStat ? ' STAT' : '';

    final bagParts = <String>[];
    if (bagDrug.trim().isNotEmpty) bagParts.add(bagDrug.trim());
    if (bagVol.trim().isNotEmpty) bagParts.add('${bagVol.trim()} mL');
    if (diluent.trim().isNotEmpty) bagParts.add(diluent.trim());
    final bagSuffix = bagParts.isEmpty ? '' : ' in ${bagParts.join(' / ')}';

    if (unitLower.endsWith('/min') || unitLower.endsWith('/hr')) {
      final dur = infusionDuration.trim().isEmpty
          ? 'Continuous'
          : infusionDuration.trim();
      return '$name: Start at $cleanDose ${doseUnit.trim()} IV infusion$bagSuffix — $dur$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'mcg/dose' ||
        unitLower == 'units/dose';
    final doseSeg = isFlat
        ? '$cleanDose ${doseUnit.replaceAll('/dose', '').trim()}'
        : '$cleanDose ${doseUnit.trim()}';

    if (routeLower.contains('infusion')) {
      final dur = infusionDuration.trim().isEmpty
          ? 'Continuous'
          : infusionDuration.trim();
      return '$name: $doseSeg IV as an infusion$bagSuffix to run for $dur$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    final freqPart =
        frequency.trim().isEmpty ? statSuffix : ' ${frequency.trim()}';
    return '$name: $doseSeg ${route.trim()}$freqPart$holdSuffix'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final autoLine = buildAutoOrderLine();
    final hasOverride = overrideCtrl.text.trim().isNotEmpty;
    final previewLine = hasOverride ? overrideCtrl.text.trim() : autoLine;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ClinicalColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "Doctor's Order Preview",
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: ClinicalColors.inkPrimary,
                  ),
                ),
              ),
              if (hasOverride)
                TextButton.icon(
                  onPressed: onResetOverride,
                  icon: const Icon(Icons.restore, size: 15),
                  label: const Text(
                    'Reset to Auto',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            '• $previewLine',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: overrideCtrl,
            maxLines: 2,
            onChanged: onOverrideChanged,
            decoration: InputDecoration(
              labelText: 'Edit Order Line (optional override)',
              hintText: autoLine,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}

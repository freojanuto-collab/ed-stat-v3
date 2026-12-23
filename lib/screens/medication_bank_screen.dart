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
// Controllers inside _openAddOrEditMedicationModal:
final strengthCtrl = TextEditingController(text: existingStrength);
final routeDetailCtrl = TextEditingController(text: existingRouteDetail);
final durationCtrl = TextEditingController(text: existingDuration);
final indicationCtrl = TextEditingController(text: existingIndication);
bool isPrn = existingIsPrn;

// 1. Strength / Preparation & Concentration (right below Generic / Brand Name):
TextField(
  controller: strengthCtrl,
  onChanged: (_) => setModalState(() {}),
  decoration: const InputDecoration(
    labelText: 'Strength / Preparation (e.g., 500 mg/tab, 10 mg/tab 1 tab, 30 mg/0.3 mL)',
    isDense: true,
  ),
),

// 2. Specific Route / Administration (right below Route chips, e.g. PO, per NGT, IVTT, SQ):
TextField(
  controller: routeDetailCtrl,
  onChanged: (_) => setModalState(() {}),
  decoration: const InputDecoration(
    labelText: 'Specific Route / Delivery (e.g., PO, per NGT, IVTT, SQ, IV)',
    isDense: true,
  ),
),

// 3. Duration / Stop Criteria (works for ALL routes, not just infusions):
TextField(
  controller: durationCtrl,
  onChanged: (_) => setModalState(() {}),
  decoration: const InputDecoration(
    labelText: 'Duration / Stop Criteria (e.g., x 7 days, until stable, hold for BM ≥ 2x/day)',
    isDense: true,
  ),
),

// 4. PRN Toggle + Required Indication / Threshold:
Row(
  children: [
    FilterChip(
      label: const Text('PRN (As Needed)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      selected: isPrn,
      selectedColor: ClinicalColors.emergencyRed.withOpacity(0.14),
      onSelected: (v) => setModalState(() => isPrn = v),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: TextField(
        controller: indicationCtrl,
        onChanged: (_) => setModalState(() {}),
        decoration: InputDecoration(
          labelText: isPrn
              ? 'Indication / Threshold (Required for PRN, e.g., mild pain, T ≥ 38°C)'
              : 'Indication / Clinical Note (Optional, e.g., for BP control)',
          isDense: true,
        ),
      ),
    ),
  ],
),
final freqText = freqCtrl.text.trim();
final effectivePrn = isPrn || freqText.toUpperCase().contains('PRN');
if (effectivePrn && indicationCtrl.text.trim().isEmpty) {
  ScaffoldMessenger.of(ctx).showSnackBar(
    const SnackBar(
      content: Text('Indication / threshold is required for PRN medications.'),
      backgroundColor: ClinicalColors.emergencyRed,
    ),
  );
  return;
}
final metaSegments = <String>[
  if (strengthCtrl.text.trim().isNotEmpty) 'strength:${strengthCtrl.text.trim()}',
  if (routeDetailCtrl.text.trim().isNotEmpty) 'route_detail:${routeDetailCtrl.text.trim()}',
  if (durationCtrl.text.trim().isNotEmpty) 'duration:${durationCtrl.text.trim()}',
  if (indicationCtrl.text.trim().isNotEmpty) 'prn_reason:${indicationCtrl.text.trim()}',
  if (freeNotesCtrl.text.trim().isNotEmpty) freeNotesCtrl.text.trim(),
];
final encodedNotes = metaSegments.join(' | ');
final sigOverrideCtrl = TextEditingController(text: existingPdfOverride);
bool customSigEdited = existingPdfOverride.isNotEmpty;

String buildLiveDoctorOrderSig() {
  final gen = genericCtrl.text.trim();
  final brand = brandCtrl.text.trim();
  final name = gen.isEmpty && brand.isEmpty
      ? 'Drug Name'
      : (brand.isEmpty ? gen : '$gen ($brand)');

  final strength = strengthCtrl.text.trim();
  final strengthPart = strength.isNotEmpty ? ' ($strength)' : '';

  final doseRaw = doseCtrl.text.trim().isEmpty ? '0' : doseCtrl.text.trim();
  final unit = selectedDoseUnit.trim();
  final isFlat = unit == 'mg/dose' ||
      unit == 'g/dose' ||
      unit == 'mcg/dose' ||
      unit == 'units/dose';
  final doseSegment = isFlat
      ? '$doseRaw ${unit.replaceAll('/dose', '')}'
      : '$doseRaw $unit';

  final routeText = routeDetailCtrl.text.trim().isNotEmpty
      ? routeDetailCtrl.text.trim()
      : routeCtrl.text.trim();
  final routeLower = routeCtrl.text.trim().toLowerCase();

  final freq = freqCtrl.text.trim();
  final ind = indicationCtrl.text.trim();
  String freqPart = freq;
  if (ind.isNotEmpty) {
    if (freq.toUpperCase().contains('PRN')) {
      freqPart = '$freq $ind';
    } else if (isPrn) {
      freqPart = freqPart.isEmpty ? 'PRN $ind' : '$freqPart PRN $ind';
    } else {
      freqPart = freqPart.isEmpty ? '($ind)' : '$freqPart ($ind)';
    }
  }

  final dur = durationCtrl.text.trim();

  if (unit.endsWith('/min') || unit.endsWith('/hr') || routeLower == 'iv infusion') {
    final bagAmt = bagDrugCtrl.text.trim();
    final bagVol = bagVolCtrl.text.trim();
    final bagPart = (bagAmt.isNotEmpty && bagVol.isNotEmpty)
        ? ' ($bagAmt mg + ${bagVol}cc $selectedDiluent)'
        : '';
    final maxVal = maxDoseCtrl.text.trim();
    final maxPart = maxVal.isNotEmpty ? ' [Max $maxVal $selectedMaxUnit]' : '';
    final durPart = dur.isNotEmpty ? ' — $dur' : '';
    return '$name$strengthPart$bagPart: Start at $doseRaw $unit IV infusion$maxPart$durPart'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  final durPart =
      (dur.isNotEmpty && dur.toLowerCase() != 'continuous') ? ', $dur' : '';
  return '$name$strengthPart: $doseSegment $routeText${freqPart.isEmpty ? "" : " $freqPart"}$durPart'
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
const SizedBox(height: 12),
Container(
  width: double.infinity,
  padding: const EdgeInsets.all(10),
  decoration: BoxDecoration(
    color: ClinicalColors.normalGreen.withOpacity(0.07),
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: ClinicalColors.normalGreen.withOpacity(0.45)),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              "DOCTORS ORDER / SIG PREVIEW (SHOWN IN CHART & PDF)",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: ClinicalColors.normalGreen,
              ),
            ),
          ),
          if (customSigEdited)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: () => setModalState(() {
                customSigEdited = false;
                sigOverrideCtrl.text = buildLiveDoctorOrderSig();
              }),
              child: const Text('Reset Auto-Sig', style: TextStyle(fontSize: 11)),
            ),
        ],
      ),
      const SizedBox(height: 6),
      TextField(
        controller: sigOverrideCtrl,
        maxLines: 2,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        onChanged: (_) => customSigEdited = true,
        decoration: const InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          hintText: 'Auto-generated Doctors Order line...',
        ),
      ),
    ],
  ),
),

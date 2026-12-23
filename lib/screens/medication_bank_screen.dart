import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class MedOrderPreviewCard extends StatelessWidget {
  final String genericName;
  final String brandName;
  final String strength;
  final bool isStat;
  final bool isPrn;
  final String route;
  final String routeDetail;
  final String doseValue;
  final String doseUnit;
  final String bagDrug;
  final String bagVol;
  final String diluent;
  final String maxDose;
  final String maxUnit;
  final String infusionDuration;
  final String frequency;
  final String indication;
  final String holdNote;
  final TextEditingController overrideCtrl;
  final VoidCallback onResetOverride;
  final ValueChanged<String>? onOverrideChanged;

  const MedOrderPreviewCard({
    super.key,
    required this.genericName,
    required this.brandName,
    this.strength = '',
    required this.isStat,
    this.isPrn = false,
    required this.route,
    this.routeDetail = '',
    required this.doseValue,
    required this.doseUnit,
    this.bagDrug = '',
    this.bagVol = '',
    this.diluent = '',
    this.maxDose = '',
    this.maxUnit = '',
    required this.infusionDuration,
    required this.frequency,
    this.indication = '',
    required this.holdNote,
    required this.overrideCtrl,
    required this.onResetOverride,
    this.onOverrideChanged,
  });

  String buildAutoOrderLine() {
    final g = genericName.trim();
    final b = brandName.trim();
    final name = b.isEmpty ? (g.isEmpty ? 'Medication' : g) : '$g ($b)';
    final strengthPart = strength.trim().isEmpty ? '' : ' (${strength.trim()})';

    final unit = doseUnit.trim();
    final unitLower = unit.toLowerCase();
    final routeLower = route.trim().toLowerCase();
    final cleanDose = doseValue.trim().isEmpty ? '___' : doseValue.trim();

    final effectiveRoute = routeDetail.trim().isNotEmpty
        ? routeDetail.trim()
        : (route.trim().isEmpty ? 'PO' : route.trim());

    final holdSuffix =
        holdNote.trim().isEmpty ? '' : '; Hold ${holdNote.trim()}';

    final freq = frequency.trim();
    final ind = indication.trim();
    String schedulePart = freq;
    if (ind.isNotEmpty) {
      if (freq.toUpperCase().contains('PRN')) {
        schedulePart = '$freq $ind';
      } else if (isPrn) {
        schedulePart =
            schedulePart.isEmpty ? 'PRN $ind' : '$schedulePart PRN $ind';
      } else {
        schedulePart = schedulePart.isEmpty ? '($ind)' : '$schedulePart ($ind)';
      }
    } else if (isStat && !freq.toUpperCase().contains('STAT')) {
      schedulePart = schedulePart.isEmpty ? 'STAT' : '$schedulePart STAT';
    }

    final dur = infusionDuration.trim();
    final isInfusion = unitLower.endsWith('/min') ||
        unitLower.endsWith('/hr') ||
        routeLower.contains('infusion');

    if (isInfusion) {
      final bagPart = (bagDrug.trim().isNotEmpty && bagVol.trim().isNotEmpty)
          ? ' (${bagDrug.trim()} + ${bagVol.trim()}cc ${diluent.trim().isEmpty ? "D5W" : diluent.trim()})'
          : '';
      final maxPart = maxDose.trim().isNotEmpty
          ? ' [Max ${maxDose.trim()} ${maxUnit.trim().isEmpty ? unit : maxUnit.trim()}]'
          : '';
      final durPart = dur.isEmpty ? 'Continuous' : dur;
      return '$name$strengthPart$bagPart: Start at $cleanDose $unit IV infusion$maxPart — $durPart$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'mcg/dose' ||
        unitLower == 'units/dose';
    final doseSeg = isFlat
        ? '$cleanDose ${unit.replaceAll('/dose', '').trim()}'
        : '$cleanDose $unit';
    final durPart =
        (dur.isNotEmpty && dur.toLowerCase() != 'continuous') ? ', $dur' : '';

    return '$name$strengthPart: $doseSeg $effectiveRoute${schedulePart.isEmpty ? "" : " $schedulePart"}$durPart$holdSuffix'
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
        color: ClinicalColors.normalGreen.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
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
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: ClinicalColors.normalGreen,
                  ),
                ),
              ),
              if (hasOverride)
                TextButton.icon(
                  onPressed: onResetOverride,
                  icon: const Icon(Icons.restore, size: 15),
                  label: const Text(
                    'Reset Auto-Sig',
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
              filled: true,
              fillColor: Colors.white,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}

// Inside _ActivePatientScreenState:
final Map<String, _LabUnit> _labUnitOverrides = {};
_LabUnit? _draggingLabUnit;

String _labKey(String lab) => lab.trim().toUpperCase();

String _encodeLabUnitOverrides() {
  if (_labUnitOverrides.isEmpty) return '';
  return _labUnitOverrides.entries
      .map((e) => '${e.key}=${e.value.name}')
      .join('|');
}

void _decodeLabUnitOverrides(String raw) {
  _labUnitOverrides.clear();
  if (raw.trim().isEmpty) return;
  for (final part in raw.split('|')) {
    final idx = part.indexOf('=');
    if (idx <= 0) continue;
    final key = part.substring(0, idx).trim().toUpperCase();
    final unitName = part.substring(idx + 1).trim().toLowerCase();
    for (final u in _LabUnit.values) {
      if (u.name == unitName) {
        _labUnitOverrides[key] = u;
        break;
      }
    }
  }
}

void _assignLabToUnit(String lab, _LabUnit targetUnit, DoctorOrderSet o) {
  final key = _labKey(lab);
  final updated = o.copyWith();
  if (!updated.labsSelected.contains(lab)) {
    updated.labsSelected.add(lab);
  }
  _labUnitOverrides[key] = targetUnit;
  updated.secondarySurvey['lab_unit_overrides'] = _encodeLabUnitOverrides();
  setState(() => _draggingLabUnit = null);
  widget.onOrderUpdated(updated);
}

String _labUnitShortLabel(_LabUnit u) {
  switch (u) {
    case _LabUnit.poct:
      return 'POCT';
    case _LabUnit.laboratory:
      return 'Laboratory';
    case _LabUnit.radiology:
      return 'Radiology';
    case _LabUnit.respiratory:
      return 'Respiratory';
  }
}

_LabUnit _classifyLabUnit(String item) {
  final override = _labUnitOverrides[_labKey(item)];
  if (override != null) return override;

  final s = item.trim().toUpperCase();
  if (s.contains('ECG') ||
      s.contains('POCUS') ||
      s.contains('PREGNANCY') ||
      s.contains('POCT')) {
    return _LabUnit.poct;
  }
  if (s.contains('ABG') || s.contains('VBG') || s.contains('BLOOD GAS')) {
    return _LabUnit.respiratory;
  }
  if (s.contains('CHEST') ||
      s.contains('X-RAY') ||
      s.contains('XRAY') ||
      s.contains('CT') ||
      s.contains('MRI') ||
      s.contains('UTZ') ||
      s.contains('ULTRASOUND') ||
      s.contains('PELVIS') ||
      s.contains('CRANIUM') ||
      s.contains('DOPPLER') ||
      s.contains('ECHO') ||
      s.contains('ANGIO')) {
    return _LabUnit.radiology;
  }
  return _LabUnit.laboratory;
}
Widget _buildGroupedLabsSection(DoctorOrderSet o) {
  List<String> byUnit(_LabUnit u) =>
      o.labsSelected.where((lab) => _classifyLabUnit(lab) == u).toList();

  Widget buildUnitDropZone(String heading, _LabUnit unit, List<String> items) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) =>
          _assignLabToUnit(details.data, unit, o),
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isHovering
                ? ClinicalColors.normalGreen.withOpacity(0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isHovering
                  ? ClinicalColors.normalGreen
                  : ClinicalColors.subtleBorder,
              width: isHovering ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      heading,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        color: ClinicalColors.inkPrimary,
                      ),
                    ),
                  ),
                  if (isHovering)
                    const Text(
                      'Drop here',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ClinicalColors.normalGreen,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (items.isEmpty)
                const Text(
                  'Drag a lab here',
                  style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: items.map((lab) {
                    final chipBody = Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: ClinicalColors.subtleBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.drag_indicator,
                              size: 14, color: Colors.black54),
                          const SizedBox(width: 4),
                          Text(lab, style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 2),
                          PopupMenuButton<_LabUnit>(
                            tooltip: 'Move to unit',
                            padding: EdgeInsets.zero,
                            iconSize: 16,
                            itemBuilder: (_) => _LabUnit.values
                                .map((target) => PopupMenuItem<_LabUnit>(
                                      value: target,
                                      enabled: target != unit,
                                      child: Text(
                                          'Move to ${_labUnitShortLabel(target)}'),
                                    ))
                                .toList(),
                            onSelected: (target) =>
                                _assignLabToUnit(lab, target, o),
                          ),
                          InkWell(
                            onTap: () {
                              final updated = o.copyWith();
                              updated.labsSelected.remove(lab);
                              _labUnitOverrides.remove(_labKey(lab));
                              updated.secondarySurvey['lab_unit_overrides'] =
                                  _encodeLabUnitOverrides();
                              widget.onOrderUpdated(updated);
                            },
                            child: const Padding(
                              padding: EdgeInsets.only(left: 2),
                              child: Icon(Icons.close, size: 15),
                            ),
                          ),
                        ],
                      ),
                    );

                    return Draggable<String>(
                      data: lab,
                      onDragStarted: () =>
                          setState(() => _draggingLabUnit = unit),
                      onDragEnd: (_) =>
                          setState(() => _draggingLabUnit = null),
                      feedback: Material(
                        elevation: 4,
                        borderRadius: BorderRadius.circular(20),
                        child: chipBody,
                      ),
                      childWhenDragging: Opacity(opacity: 0.4, child: chipBody),
                      child: chipBody,
                    );
                  }).toList(),
                ),
            ],
          ),
        );
      },
    );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      buildUnitDropZone(
          '1. POCT (Point of Care Testing)', _LabUnit.poct, byUnit(_LabUnit.poct)),
      buildUnitDropZone('2. Laboratory Unit', _LabUnit.laboratory,
          byUnit(_LabUnit.laboratory)),
      buildUnitDropZone('3. Radiology Unit', _LabUnit.radiology,
          byUnit(_LabUnit.radiology)),
      buildUnitDropZone('4. Respiratory Unit', _LabUnit.respiratory,
          byUnit(_LabUnit.respiratory)),
      if (_draggingLabUnit != null)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'Tip: Drop onto any section border above, or use the menu icon on a chip.',
            style: TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ),
    ],
  );
}

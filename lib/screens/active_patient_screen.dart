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

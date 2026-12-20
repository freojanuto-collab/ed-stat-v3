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

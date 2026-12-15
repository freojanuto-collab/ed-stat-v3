void _openPdfPreview() async {
    if (widget.orderSet == null) return;
    final syncedOrder = widget.orderSet!.copyWith(
      coManagement: _coMgmtCtrl.text.trim(),
      attendingInformedName: _informedDrCtrl.text.trim(),
      attendingInformedTime: _informedTimeCtrl.text.trim(),
      reassessmentNote: _reassessmentCtrl.text.trim(),
    );
    syncedOrder.admission['room'] = _roomCtrl.text.trim();
    syncedOrder.admission['disposition'] = _dispositionCtrl.text.trim();
    if (_heightCtrl.text.trim().isNotEmpty) {
      syncedOrder.admission['height_cm'] = _heightCtrl.text.trim();
    }
    if (_admittingDrCtrl.text.trim().isNotEmpty) {
      syncedOrder.admission['service'] = _admittingDrCtrl.text.trim();
    }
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
          egfrMlMin: _egfrMlMin,
          dateTimeStr: _dateTimeCtrl.text.trim(),
          doctorName: _doctorNameCtrl.text.trim(),
          licenseNo: _licenseCtrl.text.trim(),
          attendingEmPhysician: _admittingDrCtrl.text.trim(),
          orderSet: syncedOrder,
        ),
      ),
    );
  }
}

class _RsiDrugOption {
  final String id;
  final String phase;
  final String chipLabel;
  final String drugName;
  final double mkDose;
  final String doseUnit;
  final double concPerMl;
  final String concUnit;
  final String route;
  final double? maxDoseCap;
  final String? clinicalNote;

  const _RsiDrugOption({
    required this.id,
    required this.phase,
    required this.chipLabel,
    required this.drugName,
    required this.mkDose,
    required this.doseUnit,
    required this.concPerMl,
    required this.concUnit,
    required this.route,
    this.maxDoseCap,
    this.clinicalNote,
  });
}

class _SelectedRsiEntry {
  final _RsiDrugOption option;

  const _SelectedRsiEntry({required this.option});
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

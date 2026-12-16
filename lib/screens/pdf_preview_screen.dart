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
    syncedOrder.secondarySurvey['previous_labs'] = _prevLabsCtrl.text.trim();
    syncedOrder.secondarySurvey['refusal_types'] =
        _selectedRefusalTypes.join(',');
    syncedOrder.secondarySurvey['refusal_note'] = _refusalNoteCtrl.text.trim();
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
          refusalNote: _refusalNoteCtrl.text.trim(),
          orderSet: syncedOrder,
        ),
      ),
    );
  }

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';

class MedicationBankScreen extends StatefulWidget {
  const MedicationBankScreen({super.key});

  @override
  State<MedicationBankScreen> createState() => _MedicationBankScreenState();
}

class _MedicationBankScreenState extends State<MedicationBankScreen> {
  final _searchCtrl = TextEditingController();
  List<CustomMedication> _meds = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMeds();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMeds() async {
    final list = await LocalDbService.getMedications();
    if (!mounted) return;
    setState(() {
      _meds = list;
      _loading = false;
    });
  }

  static String cleanNumber(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toString();

  static String getMetaTag(String notes, String prefix) {
    for (final segment in notes.split('|')) {
      final s = segment.trim();
      if (s.toLowerCase().startsWith(prefix.toLowerCase())) {
        return s.substring(prefix.length).trim();
      }
    }
    return '';
  }

  static String baseMassUnit(String u) {
    final l = u.toLowerCase();
    if (l.startsWith('units')) return 'units';
    if (l.startsWith('mcg')) return 'mcg';
    if (l.startsWith('g/')) return 'g';
    return 'mg';
  }

  static String formatDisplayTitle(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    return b.isEmpty ? g : '$g ($b)';
  }

  static double computeCcPerHr({
    required double rate,
    required String rateUnit,
    required double bagAmt,
    required double bagMl,
  }) {
    if (bagAmt <= 0 || bagMl <= 0 || rate <= 0) return 0.0;
    final amtHr = rateUnit.toLowerCase().endsWith('/min') ? rate * 60.0 : rate;
    final bagUnitAmt =
        (rateUnit.toLowerCase().startsWith('mcg') && bagAmt <= 500)
            ? bagAmt * 1000.0
            : bagAmt;
    return (amtHr / bagUnitAmt) * bagMl;
  }

  /// Generates the auto-formatted order line exactly as it renders in Active Patient & PDF Preview.
  static String buildAutoPdfOrderLine(
    CustomMedication med, {
    double sampleWeightKg = 60.0,
  }) {
    final customOverride = getMetaTag(med.notes, 'pdf_override:');
    if (customOverride.isNotEmpty) return customOverride;

    final name = formatDisplayTitle(med);
    final cleanVal = cleanNumber(med.doseValue);
    final unitLower = med.doseUnit.trim().toLowerCase();
    final routeLower = med.route.trim().toLowerCase();
    final massUnit = baseMassUnit(med.doseUnit);
    final duration = getMetaTag(med, 'duration:');
    final durText = duration.isEmpty ? 'Continuous' : duration;
    final holdNote = getMetaTag(med, 'hold:');
    final holdSuffix = holdNote.isEmpty ? '' : '; Hold $holdNote';
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';

    if (routeLower.contains('bolus') && routeLower.contains('infusion')) {
      final rawBolus =
          unitLower.contains('/kg') ? med.doseValue * sampleWeightKg : med.doseValue;
      final cap = med.maxDailyMg;
      final exceeded = cap > 0 && rawBolus > cap;
      final finalBolus = exceeded ? cap : rawBolus;
      final bolusStr = cleanNumber(double.parse(finalBolus.toStringAsFixed(1)));
      final capNote =
          exceeded ? ' [capped at Max ${cleanNumber(cap)} $massUnit]' : '';
      final bolusLine = '$name: $bolusStr $massUnit IV Push bolus$capNote';

      final infRate = double.tryParse(getMetaTag(med, 'inf_rate:')) ?? 0.0;
      if (infRate <= 0) return bolusLine;
      final infUnit = getMetaTag(med, 'inf_unit:');
      final infMax = double.tryParse(getMetaTag(med, 'inf_max:')) ?? 0.0;
      final infMaxUnit = getMetaTag(med, 'inf_max_unit:');
      final infMassUnit = baseMassUnit(infUnit);
      final isInfPerKg = infUnit.toLowerCase().contains('/kg');

      final rawInf = isInfPerKg ? infRate * sampleWeightKg : infRate;
      final finalInf = (infMax > 0 && rawInf > infMax) ? infMax : rawInf;
      final outUnit = isInfPerKg
          ? infUnit.replaceFirst(RegExp(r'/kg', caseSensitive: false), '')
          : infUnit;

      final bagAmt = double.tryParse(getMetaTag(med, 'bag_amt:')) ?? 0.0;
      final bagMl = double.tryParse(getMetaTag(med, 'bag_ml:')) ?? 0.0;
      final bagDilRaw = getMetaTag(med, 'bag_diluent:');
      final bagDil = bagDilRaw.isEmpty ? 'PNSS' : bagDilRaw.toUpperCase();
      final ccPerHr = computeCcPerHr(
        rate: finalInf,
        rateUnit: outUnit,
        bagAmt: bagAmt,
        bagMl: bagMl,
      );

      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${cleanNumber(bagAmt)} $infMassUnit + ${cleanNumber(bagMl)}cc $bagDil)'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final maxLabel = infMax > 0
          ? ' [Max ${cleanNumber(infMax)} ${infMaxUnit.isEmpty ? "$infMassUnit/hr" : infMaxUnit}]'
          : '';
      return '$bolusLine\n$name Drip$bagLabel: Start at ${cleanNumber(double.parse(finalInf.toStringAsFixed(1)))} $outUnit$ccLabel continuous IV infusion$maxLabel — $durText$holdSuffix';
    }

    if (unitLower.endsWith('/min') || unitLower.endsWith('/hr')) {
      final isPerKg = unitLower.contains('/kg');
      final rawRate =
          isPerKg ? med.doseValue * sampleWeightKg : med.doseValue;
      final capVal = med.maxDailyMg;
      final finalRate = (capVal > 0 && rawRate > capVal) ? capVal : rawRate;
      final outUnit = isPerKg
          ? med.doseUnit.replaceFirst(RegExp(r'/kg', caseSensitive: false), '')
          : med.doseUnit;

      final bagAmt = double.tryParse(getMetaTag(med, 'bag_amt:')) ?? 0.0;
      final bagMl = double.tryParse(getMetaTag(med, 'bag_ml:')) ?? 0.0;
      final bagDilRaw = getMetaTag(med, 'bag_diluent:');
      final bagDil = bagDilRaw.isEmpty ? 'PNSS' : bagDilRaw.toUpperCase();
      final ccPerHr = computeCcPerHr(
        rate: finalRate,
        rateUnit: outUnit,
        bagAmt: bagAmt,
        bagMl: bagMl,
      );

      final bagLabel = (bagAmt > 0 && bagMl > 0)
          ? ' (${cleanNumber(bagAmt)} $massUnit + ${cleanNumber(bagMl)}cc $bagDil)'
          : '';
      final ccLabel =
          ccPerHr > 0 ? ' (${ccPerHr.toStringAsFixed(1)} cc/hr)' : '';
      final maxTag = getMetaTag(med, 'maxunit:');
      final maxLabel = capVal > 0
          ? ' [Max ${cleanNumber(capVal)} ${maxTag.isEmpty ? outUnit : maxTag}]'
          : '';
      return '$name Drip$bagLabel: Start at ${cleanNumber(double.parse(finalRate.toStringAsFixed(2)))} $outUnit$ccLabel IV infusion$maxLabel — $durText$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'mcg/dose' ||
        unitLower == 'units/dose';
    String doseSegment;
    if (isFlat) {
      doseSegment = '$cleanVal ${unitLower == 'g/dose' ? 'g' : massUnit}';
    } else if (unitLower == 'mg/kg/dose' ||
        unitLower == 'units/kg' ||
        unitLower == 'mcg/kg') {
      double totalVal = med.doseValue * sampleWeightKg;
      if (med.maxDailyMg > 0 && totalVal > med.maxDailyMg) {
        totalVal = med.maxDailyMg;
      }
      final volStr = med.stockMg > 0
          ? ' (${((totalVal / med.stockMg) * med.stockMl).toStringAsFixed(1)} mL)'
          : '';
      doseSegment =
          '${cleanNumber(double.parse(totalVal.toStringAsFixed(1)))} $massUnit$volStr ($cleanVal ${med.doseUnit})';
    } else if (unitLower == 'mg/kg/day') {
      final div = med.dividesPerDay > 0 ? med.dividesPerDay : 1;
      final perDoseMg = (med.doseValue * sampleWeightKg) / div;
      final volStr = med.stockMg > 0
          ? ' (${((perDoseMg / med.stockMg) * med.stockMl).toStringAsFixed(1)} mL)'
          : '';
      doseSegment =
          '${cleanNumber(double.parse(perDoseMg.toStringAsFixed(1)))} mg$volStr ($cleanVal mg/kg/day)';
    } else {
      doseSegment = '$cleanVal ${med.doseUnit}';
    }

    if (routeLower.contains('infusion')) {
      return '$name: $doseSegment IV as an infusion to run for $durText$freqPart$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    return '$name: $doseSegment ${med.route.trim()}$freqPart$holdSuffix'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _openMedEditor({CustomMedication? existing}) async {
    final saved = await showDialog<CustomMedication>(
      context: context,
      builder: (_) => _MedicationEditorDialog(existing: existing),
    );
    if (saved == null) return;
    await LocalDbService.saveMedication(saved);
    await _loadMeds();
  }

  Future<void> _deleteMed(CustomMedication med) async {
    await LocalDbService.deleteMedication(med.id);
    await _loadMeds();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _meds
        : _meds
            .where((m) =>
                m.genericName.toLowerCase().contains(q) ||
                m.brandName.toLowerCase().contains(q) ||
                m.route.toLowerCase().contains(q))
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medication Bank'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ClinicalColors.normalGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _openMedEditor(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Medication'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText:
                    'Search Medication Bank (${_meds.length} medications)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: q.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const Center(
                        child: Text('No medications found in Medication Bank.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) {
                          final med = filtered[i];
                          final pdfLine = buildAutoPdfOrderLine(med);
                          final hasOverride =
                              getMetaTag(med.notes, 'pdf_override:').isNotEmpty;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          formatDisplayTitle(med),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: (med.isEmergency
                                                  ? ClinicalColors.emergencyRed
                                                  : ClinicalColors.normalGreen)
                                              .withOpacity(0.12),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          med.isEmergency ? 'STAT' : 'MAINT',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: med.isEmergency
                                                ? ClinicalColors.emergencyRed
                                                : ClinicalColors.normalGreen,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit Medication & PDF Order',
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 19),
                                        onPressed: () =>
                                            _openMedEditor(existing: med),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        icon: const Icon(Icons.delete_outline,
                                            size: 19,
                                            color: ClinicalColors.emergencyRed),
                                        onPressed: () => _deleteMed(med),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                          color: ClinicalColors.subtleBorder),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              hasOverride
                                                  ? 'PDF ORDER PREVIEW (CUSTOM EDITED):'
                                                  : 'PDF ORDER PREVIEW (AUTO-FORMATTED):',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.4,
                                                color: hasOverride
                                                    ? ClinicalColors
                                                        .emergencyRed
                                                    : ClinicalColors
                                                        .normalGreen,
                                              ),
                                            ),
                                            const Spacer(),
                                            InkWell(
                                              onTap: () =>
                                                  _openMedEditor(existing: med),
                                              child: const Text(
                                                'Edit Order Text',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '• $pdfLine',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _MedicationEditorDialog extends StatefulWidget {
  final CustomMedication? existing;

  const _MedicationEditorDialog({this.existing});

  @override
  State<_MedicationEditorDialog> createState() =>
      _MedicationEditorDialogState();
}

class _MedicationEditorDialogState extends State<_MedicationEditorDialog> {
  late TextEditingController _genericCtrl;
  late TextEditingController _brandCtrl;
  late TextEditingController _doseValCtrl;
  String _doseUnit = 'mg/dose';
  String _route = 'IV';
  late TextEditingController _freqCtrl;
  late TextEditingController _dividesCtrl;
  late TextEditingController _maxDailyCtrl;
  late TextEditingController _stockMgCtrl;
  late TextEditingController _stockMlCtrl;
  late TextEditingController _durationCtrl;
  late TextEditingController _bagAmtCtrl;
  late TextEditingController _bagMlCtrl;
  late TextEditingController _bagDiluentCtrl;
  late TextEditingController _holdCtrl;
  late TextEditingController _notesCtrl;
  late TextEditingController _pdfPreviewCtrl;

  bool _isEmergency = false;
  bool _manualPdfEdit = false;

  static const _doseUnits = [
    'mg/dose',
    'g/dose',
    'mcg/dose',
    'units/dose',
    'mg/kg/dose',
    'mg/kg/day',
    'mcg/kg',
    'units/kg',
    'mcg/min',
    'mcg/kg/min',
    'mg/hr',
    'units/hr',
  ];

  static const _routes = [
    'PO',
    'SL',
    'IV',
    'SIVP',
    'IV Infusion',
    'IV Bolus + Infusion',
    'IM',
    'SQ',
    'Nebulization',
    'PR',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _genericCtrl = TextEditingController(text: e?.genericName ?? '');
    _brandCtrl = TextEditingController(text: e?.brandName ?? '');
    _doseValCtrl = TextEditingController(
        text: e != null
            ? _MedicationBankScreenState.cleanNumber(e.doseValue)
            : '');
    _doseUnit = (e != null && _doseUnits.contains(e.doseUnit))
        ? e.doseUnit
        : 'mg/dose';
    _route = (e != null && _routes.contains(e.route)) ? e.route : 'IV';
    _freqCtrl = TextEditingController(text: e?.frequency ?? '');
    _dividesCtrl =
        TextEditingController(text: (e?.dividesPerDay ?? 1).toString());
    _maxDailyCtrl = TextEditingController(
        text: (e != null && e.maxDailyMg > 0)
            ? _MedicationBankScreenState.cleanNumber(e.maxDailyMg)
            : '');
    _stockMgCtrl = TextEditingController(
        text: (e != null && e.stockMg > 0)
            ? _MedicationBankScreenState.cleanNumber(e.stockMg)
            : '');
    _stockMlCtrl = TextEditingController(
        text: (e != null && e.stockMl > 0)
            ? _MedicationBankScreenState.cleanNumber(e.stockMl)
            : '');
    _isEmergency = e?.isEmergency ?? false;

    final rawNotes = e?.notes ?? '';
    _durationCtrl = TextEditingController(
        text: _MedicationBankScreenState.getMetaTag(rawNotes, 'duration:'));
    _bagAmtCtrl = TextEditingController(
        text: _MedicationBankScreenState.getMetaTag(rawNotes, 'bag_amt:'));
    _bagMlCtrl = TextEditingController(
        text: _MedicationBankScreenState.getMetaTag(rawNotes, 'bag_ml:'));
    _bagDiluentCtrl = TextEditingController(
        text: _MedicationBankScreenState.getMetaTag(rawNotes, 'bag_diluent:'));
    _holdCtrl = TextEditingController(
        text: _MedicationBankScreenState.getMetaTag(rawNotes, 'hold:'));

    final existingOverride =
        _MedicationBankScreenState.getMetaTag(rawNotes, 'pdf_override:');
    _manualPdfEdit = existingOverride.isNotEmpty;

    final cleanFreeNotes = rawNotes
        .split('|')
        .map((s) => s.trim())
        .where((s) =>
            s.isNotEmpty &&
            !s.toLowerCase().startsWith('duration:') &&
            !s.toLowerCase().startsWith('bag_amt:') &&
            !s.toLowerCase().startsWith('bag_ml:') &&
            !s.toLowerCase().startsWith('bag_diluent:') &&
            !s.toLowerCase().startsWith('hold:') &&
            !s.toLowerCase().startsWith('pdf_override:'))
        .join(' | ');
    _notesCtrl = TextEditingController(text: cleanFreeNotes);

    _pdfPreviewCtrl = TextEditingController(
      text: _manualPdfEdit
          ? existingOverride
          : _MedicationBankScreenState.buildAutoPdfOrderLine(
              _buildCandidate(includeOverride: false),
            ),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _genericCtrl,
      _brandCtrl,
      _doseValCtrl,
      _freqCtrl,
      _dividesCtrl,
      _maxDailyCtrl,
      _stockMgCtrl,
      _stockMlCtrl,
      _durationCtrl,
      _bagAmtCtrl,
      _bagMlCtrl,
      _bagDiluentCtrl,
      _holdCtrl,
      _notesCtrl,
      _pdfPreviewCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  CustomMedication _buildCandidate({required bool includeOverride}) {
    final segments = <String>[];
    if (_durationCtrl.text.trim().isNotEmpty) {
      segments.add('duration:${_durationCtrl.text.trim()}');
    }
    if (_bagAmtCtrl.text.trim().isNotEmpty) {
      segments.add('bag_amt:${_bagAmtCtrl.text.trim()}');
    }
    if (_bagMlCtrl.text.trim().isNotEmpty) {
      segments.add('bag_ml:${_bagMlCtrl.text.trim()}');
    }
    if (_bagDiluentCtrl.text.trim().isNotEmpty) {
      segments.add('bag_diluent:${_bagDiluentCtrl.text.trim()}');
    }
    if (_holdCtrl.text.trim().isNotEmpty) {
      segments.add('hold:${_holdCtrl.text.trim()}');
    }
    if (includeOverride &&
        _manualPdfEdit &&
        _pdfPreviewCtrl.text.trim().isNotEmpty) {
      segments.add('pdf_override:${_pdfPreviewCtrl.text.trim()}');
    }
    if (_notesCtrl.text.trim().isNotEmpty) {
      segments.add(_notesCtrl.text.trim());
    }

    return CustomMedication(
      id: widget.existing?.id ?? const Uuid().v4(),
      genericName: _genericCtrl.text.trim(),
      brandName: _brandCtrl.text.trim(),
      doseValue: double.tryParse(_doseValCtrl.text.trim()) ?? 0.0,
      doseUnit: _doseUnit,
      route: _route,
      frequency: _freqCtrl.text.trim(),
      dividesPerDay: int.tryParse(_dividesCtrl.text.trim()) ?? 1,
      maxDailyMg: double.tryParse(_maxDailyCtrl.text.trim()) ?? 0.0,
      stockMg: double.tryParse(_stockMgCtrl.text.trim()) ?? 0.0,
      stockMl: double.tryParse(_stockMlCtrl.text.trim()) ?? 0.0,
      isEmergency: _isEmergency,
      notes: segments.join(' | '),
    );
  }

  void _refreshAutoPreview() {
    if (_manualPdfEdit) return;
    final autoLine = _MedicationBankScreenState.buildAutoPdfOrderLine(
      _buildCandidate(includeOverride: false),
    );
    _pdfPreviewCtrl.text = autoLine;
  }

  @override
  Widget build(BuildContext context) {
    final isDripOrInfusion = _route.toLowerCase().contains('infusion') ||
        _doseUnit.endsWith('/min') ||
        _doseUnit.endsWith('/hr');

    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Add Medication to Bank'
            : 'Edit Medication & PDF Order Format',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _genericCtrl,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Generic Name *',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _brandCtrl,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Brand / Tag (e.g. LD)',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: ClinicalColors.emergencyRed,
                value: _isEmergency,
                onChanged: (v) => setState(() {
                  _isEmergency = v;
                  _refreshAutoPreview();
                }),
                title: const Text(
                  'STAT / Emergency Medication (routes to STAT Orders)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _doseValCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Dose / Rate',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: _doseUnit,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Dose Unit',
                        isDense: true,
                      ),
                      items: _doseUnits
                          .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _doseUnit = v;
                            _refreshAutoPreview();
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: _route,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Route',
                        isDense: true,
                      ),
                      items: _routes
                          .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _route = v;
                            _refreshAutoPreview();
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _freqCtrl,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Frequency (e.g. STAT, q8h)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _dividesCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Doses/Day',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _maxDailyCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Max Dose/Rate',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _stockMgCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Stock Strength (mg)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _stockMlCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText: 'Stock Volume (mL)',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              if (isDripOrInfusion) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bagAmtCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(_refreshAutoPreview),
                        decoration: const InputDecoration(
                          labelText: 'Bag Drug Amt',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: _bagMlCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(_refreshAutoPreview),
                        decoration: const InputDecoration(
                          labelText: 'Bag Vol (cc)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: _bagDiluentCtrl,
                        onChanged: (_) => setState(_refreshAutoPreview),
                        decoration: const InputDecoration(
                          labelText: 'Diluent (PNSS/D5W)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: _durationCtrl,
                        onChanged: (_) => setState(_refreshAutoPreview),
                        decoration: const InputDecoration(
                          labelText: 'Duration',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _holdCtrl,
                      onChanged: (_) => setState(_refreshAutoPreview),
                      decoration: const InputDecoration(
                        labelText:
                            'Hold / Precaution Condition (e.g. if SBP < 90 mmHg)',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                onChanged: (_) => setState(_refreshAutoPreview),
                decoration: const InputDecoration(
                  labelText: 'Clinical / Dilution Notes',
                  isDense: true,
                ),
              ),
              const Divider(height: 22),
              // LIVE PDF ORDER PREVIEW & EDITABLE OVERRIDE SECTION
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_manualPdfEdit
                          ? ClinicalColors.emergencyRed
                          : ClinicalColors.normalGreen)
                      .withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (_manualPdfEdit
                            ? ClinicalColors.emergencyRed
                            : ClinicalColors.normalGreen)
                        .withOpacity(0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 18,
                          color: _manualPdfEdit
                              ? ClinicalColors.emergencyRed
                              : ClinicalColors.normalGreen,
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'HOW THIS ORDER WILL SHOW IN THE PDF',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        if (_manualPdfEdit)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: ClinicalColors.normalGreen,
                            ),
                            onPressed: () {
                              setState(() {
                                _manualPdfEdit = false;
                                _refreshAutoPreview();
                              });
                            },
                            icon: const Icon(Icons.refresh, size: 15),
                            label: const Text(
                              'Reset to Auto',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          )
                        else
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: ClinicalColors.emergencyRed,
                            ),
                            onPressed: () {
                              setState(() => _manualPdfEdit = true);
                            },
                            icon: const Icon(Icons.edit, size: 15),
                            label: const Text(
                              'Edit PDF Text',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _pdfPreviewCtrl,
                      readOnly: !_manualPdfEdit,
                      maxLines: 3,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _manualPdfEdit
                            ? Colors.black87
                            : Colors.grey.shade800,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: _manualPdfEdit
                            ? Colors.white
                            : Colors.grey.shade100,
                        helperText: _manualPdfEdit
                            ? 'Custom PDF order line active — this exact wording will print on the Doctor\'s Order PDF.'
                            : 'Auto-updates live as you edit dose, route, bag, or hold fields above. Click "Edit PDF Text" to customize.',
                        helperMaxLines: 2,
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ClinicalColors.normalGreen,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (_genericCtrl.text.trim().isEmpty) return;
            Navigator.pop(context, _buildCandidate(includeOverride: true));
          },
          child: const Text('Save to Med Bank'),
        ),
      ],
    );
  }
}

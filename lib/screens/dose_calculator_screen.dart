import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../services/dose_calculator_service.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';

class DoseCalculatorScreen extends StatefulWidget {
  final Function(String line, {required bool isEmergency}) onInsertOrderLine;

  const DoseCalculatorScreen({
    super.key,
    required this.onInsertOrderLine,
  });

  @override
  State<DoseCalculatorScreen> createState() => _DoseCalculatorScreenState();
}

class _DoseCalculatorScreenState extends State<DoseCalculatorScreen> {
  final _weightCtrl = TextEditingController(text: '21');
  String _ageFilter = 'All';
  List<CustomMedication> _meds = [];

  final _dripDrugCtrl = TextEditingController(text: 'Norepinephrine (Double)');
  final _dripDoseCtrl = TextEditingController(text: '0.15');
  final _dripBagMgCtrl = TextEditingController(text: '8');
  final _dripBagMlCtrl = TextEditingController(text: '100');
  String _dripUnit = 'mcg/kg/min';
  String _dripDiluent = 'PNSS';

  double get _weightKg => double.tryParse(_weightCtrl.text.trim()) ?? 0.0;

  @override
  void initState() {
    super.initState();
    _loadMeds();
  }

  Future<void> _loadMeds() async {
    final meds = await LocalDbService.getMedications();
    if (mounted) setState(() => _meds = meds);
  }

  String _formatMedDisplayName(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    return b.isEmpty ? g : '$g ($b)';
  }

  void _applyDripPreset(
      String name, double mg, double ml, double dose, String unit, String dil) {
    setState(() {
      _dripDrugCtrl.text = name;
      _dripBagMgCtrl.text = mg.toString();
      _dripBagMlCtrl.text = ml.toString();
      _dripDoseCtrl.text = dose.toString();
      _dripUnit = unit;
      _dripDiluent = dil;
    });
  }

  String _cleanNumber(double value) {
    return value % 1 == 0 ? value.toInt().toString() : value.toString();
  }

  _ComputedMedResult _computeMedicationDose(
      CustomMedication med, String displayName) {
    final isFlatDose = med.doseUnit == 'mg/dose' || med.doseUnit == 'g/dose';

    if (isFlatDose) {
      final singleDoseMg =
          med.doseUnit == 'g/dose' ? med.doseValue * 1000.0 : med.doseValue;
      final totalDailyMg = singleDoseMg * med.dividesPerDay;
      final exceedsAdultMax =
          med.maxDailyMg > 0 && totalDailyMg > med.maxDailyMg;
      final volumeMlPerDose =
          med.stockMg > 0 ? (singleDoseMg / med.stockMg) * med.stockMl : 0.0;

      final cleanVal = _cleanNumber(med.doseValue);
      final unitShort = med.doseUnit == 'g/dose' ? 'g' : 'mg';
      final routeText = med.route.trim();
      final orderLine =
          '$displayName $cleanVal$unitShort $routeText ${med.frequency}'
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();

      return _ComputedMedResult(
        singleDoseMg: singleDoseMg,
        volumeMlPerDose: volumeMlPerDose,
        exceedsAdultMax: exceedsAdultMax,
        formattedOrderLine: orderLine,
      );
    }

    final routeLower = med.route.toLowerCase();
    final shortRoute = routeLower.contains('iv') ||
            routeLower.contains('vial') ||
            routeLower.contains('push') ||
            routeLower.contains('infusion')
        ? 'IV'
        : med.route.trim();

    final calc = DoseCalculatorService.calculateWeightDose(
      drugName: displayName,
      weightKg: _weightKg,
      doseValue: med.doseValue,
      isPerDay: med.doseUnit == 'mg/kg/day',
      dividesPerDay: med.dividesPerDay,
      frequencyLabel: med.frequency,
      stockMg: med.stockMg,
      stockMl: med.stockMl,
      maxDailyMg: med.maxDailyMg,
      routeLabel: shortRoute,
    );

    return _ComputedMedResult(
      singleDoseMg: calc.singleDoseMg,
      volumeMlPerDose: calc.volumeMlPerDose,
      exceedsAdultMax: calc.exceedsAdultMax,
      formattedOrderLine: calc.formattedOrderLine,
    );
  }

  Future<void> _showMedicationEditorDialog({CustomMedication? existing}) async {
    final genericCtrl = TextEditingController(text: existing?.genericName ?? '');
    final brandCtrl = TextEditingController(text: existing?.brandName ?? '');
    final routeCtrl =
        TextEditingController(text: existing?.route ?? 'IV Infusion');
    final doseCtrl = TextEditingController(
        text: existing != null ? existing.doseValue.toString() : '10');
    final freqCtrl =
        TextEditingController(text: existing?.frequency ?? 'TID (q8h)');
    final dividesCtrl = TextEditingController(
        text: existing != null ? existing.dividesPerDay.toString() : '3');
    final stockMgCtrl = TextEditingController(
        text: existing != null ? existing.stockMg.toString() : '250');
    final stockMlCtrl = TextEditingController(
        text: existing != null ? existing.stockMl.toString() : '5');
    final maxMgCtrl = TextEditingController(
        text: existing != null ? existing.maxDailyMg.toString() : '3000');
    final contraCtrl = TextEditingController(
        text: existing?.contraindications.join(', ') ?? '');
    final refNotesCtrl = TextEditingController(text: existing?.notes ?? '');

    final routePresets = [
      'IV Push',
      'IV Infusion',
      'Syrup/Suspension',
      'Vial',
      'Tablet/Capsule',
      'IM',
      'SubQ',
      'Nebulization',
    ];

    const doseUnits = [
      'mg/dose',
      'g/dose',
      'mg/kg/day',
      'mg/kg/dose',
    ];

    String doseUnit = doseUnits.contains(existing?.doseUnit)
        ? existing!.doseUnit
        : 'mg/kg/day';
    String ageGroup = existing?.ageGroup ?? 'Pediatric';
    bool isEmergency = existing?.isEmergency ?? false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final routeLower = routeCtrl.text.trim().toLowerCase();
          final isSyrup = routeLower.contains('syrup') ||
              routeLower.contains('suspension');
          final isTabletCap = routeLower.contains('tablet') ||
              routeLower.contains('capsule') ||
              routeLower == 'po';
          final needsPerMl = isSyrup;

          return AlertDialog(
            title: Text(existing == null
                ? 'Add Medication (Manual)'
                : 'Edit Medication'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                      controller: genericCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Generic Name (Required)')),
                  const SizedBox(height: 8),
                  TextField(
                      controller: brandCtrl,
                      decoration: const InputDecoration(
                          labelText:
                              'Brand Name (Optional — leave blank if none)')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEmergency
                          ? 'STAT / Emergency Med'
                          : 'Routine / Maintenance Med',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    value: isEmergency,
                    onChanged: (v) => setDialogState(() => isEmergency = v),
                  ),
                  DropdownButtonFormField<String>(
                    value: ageGroup,
                    items: ['Pediatric', 'Adult', 'Both']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => ageGroup = v ?? 'Pediatric'),
                    decoration: const InputDecoration(labelText: 'Population'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: routeCtrl,
                    onChanged: (val) {
                      setDialogState(() {
                        if (!val.toLowerCase().contains('syrup') &&
                            !val.toLowerCase().contains('suspension')) {
                          stockMlCtrl.text = '1';
                        }
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Route / Mode of Administration',
                      hintText:
                          'e.g., IV Push, IV Infusion, PO, IM, Nebulization',
                      suffixIcon: routeCtrl.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear route',
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                routeCtrl.clear();
                                setDialogState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: routePresets.map((preset) {
                      final selected = routeCtrl.text.trim().toLowerCase() ==
                          preset.toLowerCase();
                      return ChoiceChip(
                        label:
                            Text(preset, style: const TextStyle(fontSize: 11)),
                        selected: selected,
                        onSelected: (_) {
                          setDialogState(() {
                            routeCtrl.text = preset;
                            if (preset != 'Syrup/Suspension') {
                              stockMlCtrl.text = '1';
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: doseCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(labelText: 'Dose'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: doseUnit,
                          items: doseUnits
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setDialogState(
                              () => doseUnit = v ?? 'mg/kg/day'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: freqCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Frequency'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: dividesCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Doses / Day'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (needsPerMl)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: stockMgCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'Syrup mg (Required)'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: stockMlCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'Per mL (Required)'),
                          ),
                        ),
                      ],
                    )
                  else if (!isTabletCap)
                    TextField(
                      controller: stockMgCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Vial / Strength (mg)'),
                    )
                  else
                    TextField(
                      controller: stockMgCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Tablet / Capsule Strength (mg)'),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: maxMgCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Max Daily mg'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: contraCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Contraindications (comma-separated)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: refNotesCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Notes / Dilution Instructions'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  if (genericCtrl.text.trim().isEmpty) return;
                  final finalRoute = routeCtrl.text.trim().isEmpty
                      ? 'IV Push'
                      : routeCtrl.text.trim();
                  if (needsPerMl &&
                      ((double.tryParse(stockMlCtrl.text.trim()) ?? 0) <= 0)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Please enter mg and Per mL for Syrup/Suspension.'),
                        backgroundColor: ClinicalColors.emergencyRed,
                      ),
                    );
                    return;
                  }
                  final effectiveMl = needsPerMl
                      ? (double.tryParse(stockMlCtrl.text.trim()) ?? 5.0)
                      : 1.0;
                  final rLower = finalRoute.toLowerCase();
                  final med = CustomMedication(
                    id: existing?.id ?? const Uuid().v4(),
                    genericName: genericCtrl.text.trim(),
                    brandName: brandCtrl.text.trim(),
                    ageGroup: ageGroup,
                    route: finalRoute,
                    doseValue: double.tryParse(doseCtrl.text) ?? 10.0,
                    doseUnit: doseUnit,
                    frequency: freqCtrl.text.trim(),
                    dividesPerDay: int.tryParse(dividesCtrl.text) ?? 1,
                    maxDailyMg: double.tryParse(maxMgCtrl.text) ?? 4000.0,
                    stockMg: double.tryParse(stockMgCtrl.text) ?? 250.0,
                    stockMl: effectiveMl,
                    diluent: rLower.contains('iv') ||
                            rLower.contains('vial') ||
                            rLower.contains('infusion')
                        ? 'PNSS/D5W'
                        : 'PO',
                    isEmergency: isEmergency,
                    contraindications: contraCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(),
                    notes: refNotesCtrl.text.trim(),
                    updatedAt: DateTime.now().toUtc().toIso8601String(),
                  );
                  await LocalDbService.upsertMedication(med);
                  await _loadMeds();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Save Drug' : 'Update Drug'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maintCcHr =
        DoseCalculatorService.calculateHollidaySegarCcHr(_weightKg);
    final dripRes = DoseCalculatorService.calculateInfusionDrip(
      drugName: _dripDrugCtrl.text,
      weightKg: _weightKg,
      desiredDose: double.tryParse(_dripDoseCtrl.text) ?? 0.1,
      doseUnit: _dripUnit,
      bagDrugMgOrUnits: double.tryParse(_dripBagMgCtrl.text) ?? 8.0,
      bagVolumeMl: double.tryParse(_dripBagMlCtrl.text) ?? 100.0,
      diluentName: _dripDiluent,
    );

    final filteredMeds = _meds.where((m) {
      if (_ageFilter == 'All') return true;
      return m.ageGroup == _ageFilter || m.ageGroup == 'Both';
    }).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showMedicationEditorDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Medication'),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: ClinicalColors.subtleBorder)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _weightCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Weight (kg)',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ClinicalColors.normalGreen.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: ClinicalColors.normalGreen.withOpacity(0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '4-2-1 Maintenance: ${maintCcHr.toStringAsFixed(1)} cc/hr',
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: ClinicalColors.normalGreen)),
                        Text(
                          '24h Total: ${(maintCcHr * 24).toInt()} mL/day | Bolus (10 mL/kg): ${(_weightKg * 10).toInt()} cc',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        const Text(
                          'Guardrail: Verify dose, route & AKI/CKD eGFR adjustment before ordering.',
                          style: TextStyle(
                              fontSize: 11, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('CONTINUOUS IV DRIP CALCULATOR (cc/hr)',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                color: ClinicalColors.emergencyRed)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            ActionChip(
                              label: const Text('Norepi 8mg + 92cc PNSS',
                                  style: TextStyle(fontSize: 11)),
                              onPressed: () => _applyDripPreset(
                                  'Norepinephrine (8mg + 92cc PNSS)',
                                  8,
                                  100,
                                  0.15,
                                  'mcg/kg/min',
                                  'PNSS'),
                            ),
                            ActionChip(
                              label: const Text('Norepi 4mg + 45cc PNSS',
                                  style: TextStyle(fontSize: 11)),
                              onPressed: () => _applyDripPreset(
                                  'Norepinephrine (4mg + 45cc PNSS)',
                                  4,
                                  50,
                                  0.05,
                                  'mcg/kg/min',
                                  'PNSS'),
                            ),
                            ActionChip(
                              label: const Text('NTG 10mg + 90cc PNSS',
                                  style: TextStyle(fontSize: 11)),
                              onPressed: () => _applyDripPreset(
                                  'Nitroglycerine (10mg + 90cc PNSS)',
                                  10,
                                  100,
                                  0.5,
                                  'mcg/kg/min',
                                  'PNSS'),
                            ),
                            ActionChip(
                              label: const Text('Octreotide 500mcg/100cc D5W',
                                  style: TextStyle(fontSize: 11)),
                              onPressed: () => _applyDripPreset(
                                  'Octreotide (500mcg + D5W to 100cc)',
                                  500,
                                  100,
                                  25,
                                  'mcg/hr',
                                  'D5W'),
                            ),
                            ActionChip(
                              label: const Text('Nicardipine 10mg/100cc PNSS',
                                  style: TextStyle(fontSize: 11)),
                              onPressed: () => _applyDripPreset(
                                  'Nicardipine (10mg + 100cc PNSS)',
                                  10,
                                  100,
                                  5,
                                  'mg/hr',
                                  'PNSS'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _dripDrugCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                    labelText: 'Drip Mix', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _dripDoseCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                    labelText: 'Dose', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _dripUnit,
                                isDense: true,
                                items: [
                                  'mcg/kg/min',
                                  'mcg/min',
                                  'mcg/hr',
                                  'mg/hr',
                                  'Units/hr'
                                ]
                                    .map((u) => DropdownMenuItem(
                                        value: u,
                                        child: Text(u,
                                            style:
                                                const TextStyle(fontSize: 11))))
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _dripUnit = v ?? 'mcg/kg/min'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _dripBagMgCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                    labelText: 'Drug in Bag', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _dripBagMlCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                    labelText: 'Total Vol (mL)', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _dripDiluent,
                                isDense: true,
                                items: ['PNSS', 'D5W']
                                    .map((d) => DropdownMenuItem(
                                        value: d, child: Text(d)))
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _dripDiluent = v ?? 'PNSS'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: ClinicalColors.emergencyRed
                                .withOpacity(0.07),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${dripRes.rateCcPerHour.toStringAsFixed(1)} cc/hr',
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: ClinicalColors.emergencyRed,
                                    ),
                                  ),
                                  Text(
                                    'Microdrip: ${dripRes.rateGttsPerMin.toStringAsFixed(0)} gtts/min',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: ClinicalColors.emergencyRed,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => widget.onInsertOrderLine(
                                    dripRes.formattedOrderLine,
                                    isEmergency: true),
                                icon: const Icon(Icons.add_task, size: 16),
                                label: const Text('Insert STAT'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: ['All', 'Pediatric', 'Adult'].map((grp) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(grp),
                        selected: _ageFilter == grp,
                        onSelected: (_) => setState(() => _ageFilter = grp),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                ...filteredMeds
                    .where((m) => !m.route.toLowerCase().contains('drip'))
                    .map(
                  (med) {
                    final displayName = _formatMedDisplayName(med);
                    final calc = _computeMedicationDose(med, displayName);

                    final accentColor = med.isEmergency
                        ? ClinicalColors.emergencyRed
                        : ClinicalColors.normalGreen;

                    final routeLower = med.route.toLowerCase();
                    final isSyrup = routeLower.contains('syrup') ||
                        routeLower.contains('suspension');
                    final isTabletCap = routeLower.contains('tablet') ||
                        routeLower.contains('capsule') ||
                        routeLower == 'po';

                    final stockSummary = isSyrup
                        ? '${med.stockMg} mg / ${med.stockMl} mL'
                        : '${med.stockMg} mg (${med.route})';

                    final doseBadgeText =
                        (med.doseUnit == 'mg/dose' || med.doseUnit == 'g/dose')
                            ? '${_cleanNumber(med.doseValue)}${med.doseUnit.replaceAll('/dose', '')} (${med.doseUnit})'
                            : '${_cleanNumber(med.doseValue)} ${med.doseUnit}';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(displayName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5)),
                                ),
                                IconButton(
                                  tooltip: 'Edit Medication',
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () =>
                                      _showMedicationEditorDialog(existing: med),
                                ),
                                IconButton(
                                  tooltip: 'Delete Medication',
                                  icon: const Icon(Icons.delete_outline,
                                      size: 18,
                                      color: ClinicalColors.emergencyRed),
                                  onPressed: () async {
                                    await LocalDbService.deleteMedication(
                                        med.id);
                                    await _loadMeds();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$doseBadgeText • ${med.ageGroup} • ${med.route} • Stock: $stockSummary',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (med.notes.trim().isNotEmpty)
                              Text(
                                med.notes,
                                style: const TextStyle(
                                    fontSize: 11, fontStyle: FontStyle.italic),
                              ),
                            if (med.contraindications.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Contraindications: ${med.contraindications.join("; ")}',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: ClinicalColors.emergencyRed,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isTabletCap
                                              ? 'Give ${_cleanNumber(calc.singleDoseMg)} mg'
                                              : 'Give ${calc.volumeMlPerDose.toStringAsFixed(1)} mL (${_cleanNumber(calc.singleDoseMg)} mg)',
                                          style: TextStyle(
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w800,
                                            color: accentColor,
                                          ),
                                        ),
                                        Text(
                                          'Frequency: ${med.frequency}${calc.exceedsAdultMax ? " (Exceeds Max Daily Dose)" : ""}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: accentColor,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => widget.onInsertOrderLine(
                                        calc.formattedOrderLine,
                                        isEmergency: med.isEmergency),
                                    child: const Text('+ Order'),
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
                const SizedBox(height: 60),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComputedMedResult {
  final double singleDoseMg;
  final double volumeMlPerDose;
  final bool exceedsAdultMax;
  final String formattedOrderLine;

  const _ComputedMedResult({
    required this.singleDoseMg,
    required this.volumeMlPerDose,
    required this.exceedsAdultMax,
    required this.formattedOrderLine,
  });
}

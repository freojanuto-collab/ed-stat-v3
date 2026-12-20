import 'package:flutter/material.dart';
import '../models/medication_model.dart';
import '../models/order_set_model.dart';
import '../services/local_db_service.dart';
import '../theme/app_theme.dart';

class ManualOrderBuilderScreen extends StatefulWidget {
  final DoctorOrderSet? initialOrderSet;

  const ManualOrderBuilderScreen({
    super.key,
    this.initialOrderSet,
  });

  @override
  State<ManualOrderBuilderScreen> createState() =>
      _ManualOrderBuilderScreenState();
}

enum _LabUnit { laboratory, radiology, respiratory }

class _ManualOrderBuilderScreenState extends State<ManualOrderBuilderScreen> {
  late DoctorOrderSet _draft;

  late TextEditingController _impressionCtrl;
  late TextEditingController _coMgmtCtrl;
  late TextEditingController _airwayCtrl;
  late TextEditingController _breathingCtrl;
  late TextEditingController _circulationCtrl;
  late TextEditingController _disabilityCtrl;
  late TextEditingController _exposureCtrl;

  late TextEditingController _symptomsCtrl;
  late TextEditingController _allergiesCtrl;
  late TextEditingController _medicationsCtrl;
  late TextEditingController _pastHistoryCtrl;
  late TextEditingController _lastMealCtrl;
  late TextEditingController _eventsCtrl;

  late TextEditingController _roomCtrl;
  late TextEditingController _dispositionCtrl;
  late TextEditingController _serviceCtrl;

  late TextEditingController _o2SupportCtrl;
  late TextEditingController _vitalsCtrl;
  late TextEditingController _dietCtrl;
  late TextEditingController _activityCtrl;

  final _customLabCtrl = TextEditingController();
  final _statSearchCtrl = TextEditingController();
  final _statSearchFocus = FocusNode();
  final _statManualCtrl = TextEditingController();

  final _maintSearchCtrl = TextEditingController();
  final _maintSearchFocus = FocusNode();
  final _maintManualCtrl = TextEditingController();

  final _ivFluidManualCtrl = TextEditingController();
  final _specialOrderCtrl = TextEditingController();
  late TextEditingController _wofCtrl;

  List<CustomMedication> _medBank = [];

  static const _commonLabs = [
    // 1. Laboratory Unit
    'CBC, PLATELET COUNT',
    'BLOOD TYPING',
    'TROP I',
    'S. CREATININE',
    'S. BUN',
    'PRO-BNP',
    'CBG',
    'S. ELECTROLYTES (NA, K, CL)',
    'S. MG, ICAL',
    'PT/PTT',
    'ALT/AST',
    'ALKA PHOS',
    'BILIRUBIN',
    'ALBUMIN',
    'URINALYSIS',
    'PREGNANCY TEST',
    'STOOL EXAM',
    'BLOOD CULTURE & SENSITIVITY',
    // 2. Radiology Unit
    '12 ECG',
    'CHEST AP',
    'POCUS',
    'UTZ WHOLE ABDOMEN',
    'PELVIS AP',
    'CRANIUM PLAIN CT',
    // 3. Respiratory Unit
    'ABG / VBG',
  ];

  static const _o2Options = [
    'Room Air (O2 ONLY if SpO2 < 94%)',
    'O2 via Nasal Cannula 2-4 LPM',
    'O2 via Face Mask 6-10 LPM',
    'O2 via NRBM 10-15 LPM',
    'CPAP (FiO2 60%, PEEP 7 cmH2O)',
    'BiPAP (IPAP 12 / EPAP 6)',
    'Mechanical Ventilator (AC/VC)',
  ];

  static const _vitalsOptions = [
    'Hook to Cardiac Monitor',
    'Continuous Pulse Oximetry',
    'Vitals Q15 min',
    'Vitals Q30 min',
    'Vitals Q1 hr',
    'Vitals Q4 hrs',
    'Strict Hourly I&O',
    'I&O Qshift',
  ];

  static const _dietOptions = [
    'NPO',
    'NPO except medications',
    'DAT (Diet as Tolerated)',
    'Low Salt, Low Fat Diet',
    'Soft / Non-irritating Diet',
    'Diabetic Diet',
  ];

  String _safeText(Object? value, {String fallback = ''}) {
    if (value == null) return fallback;
    if (value is String) return value;
    if (value is List) {
      final parts = <String>[];
      for (final item in value) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) parts.add(s);
      }
      return parts.isEmpty ? fallback : parts.join(', ');
    }
    return value.toString();
  }

  String _mapSafeText(Map<String, dynamic> map, String key,
      {String fallback = ''}) {
    return _safeText(map[key], fallback: fallback);
  }

  @override
  void initState() {
    super.initState();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final fallback = DoctorOrderSet(
      id: 'manual_new',
      category: 'General',
      title: 'Manual Doctors Order',
      workingImpression: '',
      triageCategory: 'Yellow',
      isEmergency: false,
      updatedAt: nowIso,
      primarySurvey: {
        'airway': '',
        'breathing': '',
        'circulation': '',
        'disability': '',
        'exposure': '',
      },
      secondarySurvey: {
        'symptoms': '',
        'allergies': 'NKDA',
        'medications': '',
        'past_history': '',
        'last_meal': '',
        'events': '',
      },
      admission: {
        'room': 'ER / CCU',
        'disposition': 'Admit',
        'service': '',
      },
      nursing: {
        'o2_support': '',
        'vitals': '',
        'diet': '',
        'activity': '',
      },
      labsSelected: [],
      statMedications: [],
      ivFluids: [],
      maintenanceMedications: [],
      specialOrders: [],
      referrals: [],
      highRiskRedSigns: [],
      wof: '',
    );
    _draft = (widget.initialOrderSet ?? fallback).copyWith();

    final primary = Map<String, dynamic>.from(_draft.primarySurvey);
    final secondary = Map<String, dynamic>.from(_draft.secondarySurvey);
    final admission = Map<String, dynamic>.from(_draft.admission);
    final nursing = Map<String, dynamic>.from(_draft.nursing);

    final String impressionText =
        _safeText(_draft.workingImpression as Object?);
    final String coMgmtText = _safeText(_draft.coManagement as Object?);
    final String wofText = _safeText(_draft.wof as Object?);

    _impressionCtrl = TextEditingController(text: impressionText);
    _coMgmtCtrl = TextEditingController(text: coMgmtText);
    _airwayCtrl =
        TextEditingController(text: _mapSafeText(primary, 'airway'));
    _breathingCtrl =
        TextEditingController(text: _mapSafeText(primary, 'breathing'));
    _circulationCtrl =
        TextEditingController(text: _mapSafeText(primary, 'circulation'));
    _disabilityCtrl =
        TextEditingController(text: _mapSafeText(primary, 'disability'));
    _exposureCtrl =
        TextEditingController(text: _mapSafeText(primary, 'exposure'));

    _symptomsCtrl =
        TextEditingController(text: _mapSafeText(secondary, 'symptoms'));
    _allergiesCtrl = TextEditingController(
        text: _mapSafeText(secondary, 'allergies', fallback: 'NKDA'));
    _medicationsCtrl =
        TextEditingController(text: _mapSafeText(secondary, 'medications'));
    _pastHistoryCtrl =
        TextEditingController(text: _mapSafeText(secondary, 'past_history'));
    _lastMealCtrl =
        TextEditingController(text: _mapSafeText(secondary, 'last_meal'));
    _eventsCtrl =
        TextEditingController(text: _mapSafeText(secondary, 'events'));

    _roomCtrl = TextEditingController(text: _mapSafeText(admission, 'room'));
    _dispositionCtrl = TextEditingController(
        text: _mapSafeText(admission, 'disposition', fallback: 'Admit'));
    _serviceCtrl =
        TextEditingController(text: _mapSafeText(admission, 'service'));

    _o2SupportCtrl =
        TextEditingController(text: _mapSafeText(nursing, 'o2_support'));
    _vitalsCtrl = TextEditingController(text: _mapSafeText(nursing, 'vitals'));
    _dietCtrl = TextEditingController(text: _mapSafeText(nursing, 'diet'));
    _activityCtrl =
        TextEditingController(text: _mapSafeText(nursing, 'activity'));
    _wofCtrl = TextEditingController(text: wofText);

    _loadMedBank();
  }

  @override
  void dispose() {
    for (final c in [
      _impressionCtrl,
      _coMgmtCtrl,
      _airwayCtrl,
      _breathingCtrl,
      _circulationCtrl,
      _disabilityCtrl,
      _exposureCtrl,
      _symptomsCtrl,
      _allergiesCtrl,
      _medicationsCtrl,
      _pastHistoryCtrl,
      _lastMealCtrl,
      _eventsCtrl,
      _roomCtrl,
      _dispositionCtrl,
      _serviceCtrl,
      _o2SupportCtrl,
      _vitalsCtrl,
      _dietCtrl,
      _activityCtrl,
      _customLabCtrl,
      _statSearchCtrl,
      _statManualCtrl,
      _maintSearchCtrl,
      _maintManualCtrl,
      _ivFluidManualCtrl,
      _specialOrderCtrl,
      _wofCtrl,
    ]) {
      c.dispose();
    }
    _statSearchFocus.dispose();
    _maintSearchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadMedBank() async {
    final bank = await LocalDbService.getMedications();
    if (!mounted) return;
    final seen = <String>{};
    final dedup = <CustomMedication>[];
    for (final m in bank) {
      final key =
          '${m.genericName.trim().toLowerCase()}|${m.brandName.trim().toLowerCase()}|${m.doseValue}|${m.doseUnit.trim().toLowerCase()}|${m.route.trim().toLowerCase()}|${m.frequency.trim().toLowerCase()}';
      if (seen.add(key)) dedup.add(m);
    }
    setState(() => _medBank = dedup);
  }

  _LabUnit _classifyLabUnit(String item) {
    final s = item.trim().toUpperCase();
    if (s.contains('ABG') || s.contains('VBG') || s.contains('BLOOD GAS')) {
      return _LabUnit.respiratory;
    }
    if (s.contains('ECG') ||
        s.contains('CHEST') ||
        s.contains('X-RAY') ||
        s.contains('XRAY') ||
        s.contains('CT') ||
        s.contains('MRI') ||
        s.contains('UTZ') ||
        s.contains('ULTRASOUND') ||
        s.contains('POCUS') ||
        s.contains('PELVIS') ||
        s.contains('CRANIUM') ||
        s.contains('DOPPLER') ||
        s.contains('ECHO') ||
        s.contains('ANGIO')) {
      return _LabUnit.radiology;
    }
    return _LabUnit.laboratory;
  }

  String _cleanNumber(double v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toString();

  String _getMedMetaTag(CustomMedication med, String prefix) {
    for (final segment in med.notes.split('|')) {
      final s = segment.trim();
      if (s.toLowerCase().startsWith(prefix.toLowerCase())) {
        return s.substring(prefix.length).trim();
      }
    }
    return '';
  }

  String _extractInfusionDuration(CustomMedication med) {
    final val = _getMedMetaTag(med, 'duration:');
    return val.isNotEmpty ? val : 'Continuous';
  }

  String _formatMedDisplayTitle(CustomMedication med) {
    final g = med.genericName.trim();
    final b = med.brandName.trim();
    return b.isEmpty ? g : '$g ($b)';
  }

  String _formatMedSubtitle(CustomMedication med) {
    final cleanVal = _cleanNumber(med.doseValue);
    final isFlat = med.doseUnit == 'mg/dose' ||
        med.doseUnit == 'g/dose' ||
        med.doseUnit == 'units/dose';
    final doseText = isFlat
        ? '$cleanVal ${med.doseUnit.replaceAll('/dose', '')}'
        : '$cleanVal ${med.doseUnit}';
    final dur = med.route.toLowerCase().contains('infusion')
        ? ' • ${_extractInfusionDuration(med)}'
        : '';
    final freq =
        med.frequency.trim().isEmpty ? '' : ' • ${med.frequency.trim()}';
    return '$doseText • ${med.route}$dur$freq';
  }

  String _formatBankLine(CustomMedication med) {
    final customOverride = _getMedMetaTag(med, 'pdf_override:');
    if (customOverride.isNotEmpty) return customOverride;

    final name = _formatMedDisplayTitle(med);
    final cleanVal = _cleanNumber(med.doseValue);
    final unitLower = med.doseUnit.trim().toLowerCase();
    final routeLower = med.route.trim().toLowerCase();
    final freqPart =
        med.frequency.trim().isEmpty ? '' : ' ${med.frequency.trim()}';
    final holdNote = _getMedMetaTag(med, 'hold:');
    final holdSuffix = holdNote.isEmpty ? '' : '; Hold $holdNote';

    if (unitLower.endsWith('/min') || unitLower.endsWith('/hr')) {
      return '$name: Start at $cleanVal ${med.doseUnit} IV infusion — ${_extractInfusionDuration(med)}$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
    final isFlat = unitLower == 'mg/dose' ||
        unitLower == 'g/dose' ||
        unitLower == 'mcg/dose' ||
        unitLower == 'units/dose';
    final doseSeg = isFlat
        ? '$cleanVal ${med.doseUnit.replaceAll('/dose', '')}'
        : '$cleanVal ${med.doseUnit}';
    if (routeLower.contains('infusion')) {
      return '$name: $doseSeg IV as an infusion to run for ${_extractInfusionDuration(med)}$freqPart$holdSuffix'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
    return '$name: $doseSeg ${med.route.trim()}$freqPart$holdSuffix'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  void _addFromBankToTarget(CustomMedication med, {required bool isStat}) {
    final line = _formatBankLine(med);
    setState(() {
      if (isStat) {
        _draft.statMedications.add(line);
        _statSearchCtrl.clear();
        _statSearchFocus.unfocus();
      } else {
        _draft.maintenanceMedications.add(line);
        _maintSearchCtrl.clear();
        _maintSearchFocus.unfocus();
      }
    });
  }

  void _addManualStat() {
    final txt = _statManualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _draft.statMedications.add(txt);
      _statManualCtrl.clear();
    });
  }

  void _addManualMaint() {
    final txt = _maintManualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _draft.maintenanceMedications.add(txt);
      _maintManualCtrl.clear();
    });
  }

  void _addManualIvFluid() {
    final txt = _ivFluidManualCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _draft.ivFluids.add(txt);
      _ivFluidManualCtrl.clear();
    });
  }

  void _addCustomLab() {
    final lab = _customLabCtrl.text.trim();
    if (lab.isEmpty) return;
    setState(() {
      if (!_draft.labsSelected.contains(lab)) {
        _draft.labsSelected.add(lab);
      }
      _customLabCtrl.clear();
    });
  }

  void _toggleVitalsOption(String opt, bool selected) {
    final parts = _vitalsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (selected) {
      if (!parts.any((p) => p.toLowerCase() == opt.toLowerCase())) {
        parts.add(opt);
      }
    } else {
      parts.removeWhere((p) => p.toLowerCase() == opt.toLowerCase());
    }
    setState(() => _vitalsCtrl.text = parts.join(', '));
  }

  void _saveAndClose() {
    final updated = _draft.copyWith(
      workingImpression: _impressionCtrl.text.trim(),
      coManagement: _coMgmtCtrl.text.trim(),
      wof: _wofCtrl.text.trim(),
    );
    updated.primarySurvey['airway'] = _airwayCtrl.text.trim();
    updated.primarySurvey['breathing'] = _breathingCtrl.text.trim();
    updated.primarySurvey['circulation'] = _circulationCtrl.text.trim();
    updated.primarySurvey['disability'] = _disabilityCtrl.text.trim();
    updated.primarySurvey['exposure'] = _exposureCtrl.text.trim();

    updated.secondarySurvey['symptoms'] = _symptomsCtrl.text.trim();
    updated.secondarySurvey['allergies'] = _allergiesCtrl.text.trim();
    updated.secondarySurvey['medications'] = _medicationsCtrl.text.trim();
    updated.secondarySurvey['past_history'] = _pastHistoryCtrl.text.trim();
    updated.secondarySurvey['last_meal'] = _lastMealCtrl.text.trim();
    updated.secondarySurvey['events'] = _eventsCtrl.text.trim();

    updated.admission['room'] = _roomCtrl.text.trim();
    updated.admission['disposition'] = _dispositionCtrl.text.trim();
    updated.admission['service'] = _serviceCtrl.text.trim();

    updated.nursing['o2_support'] = _o2SupportCtrl.text.trim();
    updated.nursing['vitals'] = _vitalsCtrl.text.trim();
    updated.nursing['diet'] = _dietCtrl.text.trim();
    updated.nursing['activity'] = _activityCtrl.text.trim();

    Navigator.pop(context, updated);
  }

  Widget _buildBankAutocomplete({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hintText,
    required String badgeLabel,
    required Color badgeColor,
    required void Function(CustomMedication) onSelected,
  }) {
    if (_medBank.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: ClinicalColors.emergencyRed.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Medication Bank is empty. Add drugs in Med Bank & Drip.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: _loadMedBank,
            ),
          ],
        ),
      );
    }

    return RawAutocomplete<CustomMedication>(
      textEditingController: controller,
      focusNode: focusNode,
      displayStringForOption: _formatMedDisplayTitle,
      optionsBuilder: (val) {
        final q = val.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<CustomMedication>.empty();
        return _medBank.where((m) =>
            m.genericName.toLowerCase().contains(q) ||
            m.brandName.toLowerCase().contains(q) ||
            m.route.toLowerCase().contains(q));
      },
      onSelected: onSelected,
      fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
        controller: ctrl,
        focusNode: focus,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: '$hintText (${_medBank.length} loaded)...',
          prefixIcon: const Icon(Icons.search, size: 19),
          suffixIcon: ctrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    ctrl.clear();
                    setState(() {});
                  },
                )
              : null,
          isDense: true,
        ),
      ),
      optionsViewBuilder: (ctx, onSelectOption, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, maxWidth: 520),
            child: ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: options.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final med = options.elementAt(i);
                return ListTile(
                  dense: true,
                  title: Text(
                    _formatMedDisplayTitle(med),
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  subtitle: Text(
                    _formatMedSubtitle(med),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                  onTap: () => onSelectOption(med),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMedicationSubBlock({
    required String title,
    required Color accent,
    required List<String> items,
    required TextEditingController searchCtrl,
    required FocusNode searchFocus,
    required String searchHint,
    required String badgeLabel,
    required void Function(CustomMedication) onSelectFromBank,
    required TextEditingController manualCtrl,
    required String manualHint,
    required VoidCallback onAddManual,
    required void Function(int) onRemoveAt,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ClinicalColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              color: accent,
            ),
          ),
          const SizedBox(height: 8),
          _buildBankAutocomplete(
            controller: searchCtrl,
            focusNode: searchFocus,
            hintText: searchHint,
            badgeLabel: badgeLabel,
            badgeColor: accent,
            onSelected: onSelectFromBank,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: manualCtrl,
                  decoration: InputDecoration(
                    hintText: manualHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: onAddManual,
                child: const Text('+ Add'),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...items.asMap().entries.map(
                  (e) => Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('• ${e.value}'),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 15),
                        onPressed: () => onRemoveAt(e.key),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupedLabsCard() {
    final allLabItems = <String>{
      ..._commonLabs,
      ..._draft.labsSelected,
    }.toList();

    List<String> byUnit(_LabUnit unit) =>
        allLabItems.where((lab) => _classifyLabUnit(lab) == unit).toList();

    Widget buildUnitGroup(String heading, List<String> unitLabs) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: ClinicalColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: unitLabs.map((lab) {
                final selected = _draft.labsSelected.contains(lab);
                return FilterChip(
                  label: Text(
                    lab,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? Colors.white : Colors.black87,
                    ),
                  ),
                  selected: selected,
                  selectedColor: ClinicalColors.normalGreen,
                  checkmarkColor: Colors.white,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        if (!_draft.labsSelected.contains(lab)) {
                          _draft.labsSelected.add(lab);
                        }
                      } else {
                        _draft.labsSelected.remove(lab);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ),
      );
    }

    return _BuilderCard(
      title: '4. LABORATORY & IMAGING',
      accent: ClinicalColors.normalGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customLabCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Add Custom Lab / Imaging',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ClinicalColors.normalGreen,
                  foregroundColor: Colors.white,
                ),
                onPressed: _addCustomLab,
                child: const Text('+ Add'),
              ),
            ],
          ),
          buildUnitGroup(
            '1. Laboratory Unit (All Blood, Urine & Microbiology Samples)',
            byUnit(_LabUnit.laboratory),
          ),
          buildUnitGroup(
            '2. Radiology Unit (All Imaging)',
            byUnit(_LabUnit.radiology),
          ),
          buildUnitGroup(
            '3. Respiratory Unit (ABG, VBG)',
            byUnit(_LabUnit.respiratory),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentVitalsLower = _vitalsCtrl.text.toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit ABCDE & Full Orders'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ClinicalColors.normalGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: _saveAndClose,
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Apply Orders'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _BuilderCard(
            title: '1. DIAGNOSIS & DISPOSITION',
            accent: ClinicalColors.emergencyRed,
            child: Column(
              children: [
                TextField(
                  controller: _impressionCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Working Impression / Diagnosis',
                      isDense: true),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dispositionCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Disposition', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _roomCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Room / Unit', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _serviceCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Service / Admitting MD', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _coMgmtCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Co-Management', isDense: true),
                ),
              ],
            ),
          ),
          _BuilderCard(
            title: '2. PRIMARY & SECONDARY SURVEY (ABCDE & SAMPLE)',
            accent: ClinicalColors.inkPrimary,
            child: Column(
              children: [
                TextField(
                  controller: _airwayCtrl,
                  decoration: const InputDecoration(
                      labelText: 'A — Airway', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _breathingCtrl,
                  decoration: const InputDecoration(
                      labelText: 'B — Breathing', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _circulationCtrl,
                  decoration: const InputDecoration(
                      labelText: 'C — Circulation', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _disabilityCtrl,
                  decoration: const InputDecoration(
                      labelText: 'D — Disability', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _exposureCtrl,
                  decoration: const InputDecoration(
                      labelText: 'E — Exposure', isDense: true),
                ),
                const Divider(height: 16),
                TextField(
                  controller: _symptomsCtrl,
                  decoration: const InputDecoration(
                      labelText: 'S — Symptoms', isDense: true),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _allergiesCtrl,
                        decoration: const InputDecoration(
                            labelText: 'A — Allergies', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _lastMealCtrl,
                        decoration: const InputDecoration(
                            labelText: 'L — Last Meal', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _medicationsCtrl,
                  decoration: const InputDecoration(
                      labelText: 'M — Home Medications', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _pastHistoryCtrl,
                  decoration: const InputDecoration(
                      labelText: 'P — Past Medical History', isDense: true),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _eventsCtrl,
                  decoration: const InputDecoration(
                      labelText: 'E — Events Leading to Presentation',
                      isDense: true),
                ),
              ],
            ),
          ),
          _BuilderCard(
            title: '3. O2 SUPPORT, MONITORING, DIET & ACTIVITY',
            accent: ClinicalColors.normalGreen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('O2 Support',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _o2Options
                      .map((opt) => FilterChip(
                            label: Text(opt,
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _o2SupportCtrl.text.trim() == opt,
                            onSelected: (_) =>
                                setState(() => _o2SupportCtrl.text = opt),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _o2SupportCtrl,
                  decoration: const InputDecoration(isDense: true),
                ),
                const Divider(height: 16),
                const Text('Vitals & I&O Monitoring',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _vitalsOptions
                      .map((opt) => FilterChip(
                            label: Text(opt,
                                style: const TextStyle(fontSize: 11.5)),
                            selected:
                                currentVitalsLower.contains(opt.toLowerCase()),
                            onSelected: (v) => _toggleVitalsOption(opt, v),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _vitalsCtrl,
                  decoration: const InputDecoration(isDense: true),
                ),
                const Divider(height: 16),
                const Text('Diet',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _dietOptions
                      .map((opt) => FilterChip(
                            label: Text(opt,
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _dietCtrl.text.trim() == opt,
                            onSelected: (_) =>
                                setState(() => _dietCtrl.text = opt),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _dietCtrl,
                  decoration: const InputDecoration(isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _activityCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Activity / Positioning', isDense: true),
                ),
              ],
            ),
          ),
          _buildGroupedLabsCard(),
          _BuilderCard(
            title: '5. MEDICATIONS & IV FLUIDS',
            accent: ClinicalColors.emergencyRed,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMedicationSubBlock(
                  title: 'STAT Medications',
                  accent: ClinicalColors.emergencyRed,
                  items: _draft.statMedications,
                  searchCtrl: _statSearchCtrl,
                  searchFocus: _statSearchFocus,
                  searchHint: 'Search Medication Bank for STAT Meds',
                  badgeLabel: '+ STAT',
                  onSelectFromBank: (med) =>
                      _addFromBankToTarget(med, isStat: true),
                  manualCtrl: _statManualCtrl,
                  manualHint: 'Manual STAT Medication Order Line...',
                  onAddManual: _addManualStat,
                  onRemoveAt: (idx) =>
                      setState(() => _draft.statMedications.removeAt(idx)),
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ClinicalColors.subtleBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'IV Fluids',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: ClinicalColors.normalGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ivFluidManualCtrl,
                              decoration: const InputDecoration(
                                hintText:
                                    'Add IV Fluid (e.g. Line 1: 1L PNSS to run at 60 cc/hr)...',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: ClinicalColors.normalGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _addManualIvFluid,
                            child: const Text('+ Add'),
                          ),
                        ],
                      ),
                      if (_draft.ivFluids.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ..._draft.ivFluids.asMap().entries.map(
                              (e) => Row(
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text('• ${e.value}'),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close, size: 15),
                                    onPressed: () => setState(
                                        () => _draft.ivFluids.removeAt(e.key)),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
                _buildMedicationSubBlock(
                  title: 'Maintenance / PRN Medications',
                  accent: ClinicalColors.normalGreen,
                  items: _draft.maintenanceMedications,
                  searchCtrl: _maintSearchCtrl,
                  searchFocus: _maintSearchFocus,
                  searchHint:
                      'Search Medication Bank for Maintenance / PRN Meds',
                  badgeLabel: '+ Maint',
                  onSelectFromBank: (med) =>
                      _addFromBankToTarget(med, isStat: false),
                  manualCtrl: _maintManualCtrl,
                  manualHint: 'Manual Maintenance / PRN Order Line...',
                  onAddManual: _addManualMaint,
                  onRemoveAt: (idx) => setState(
                      () => _draft.maintenanceMedications.removeAt(idx)),
                ),
              ],
            ),
          ),
          _BuilderCard(
            title: '6. SPECIAL ORDERS & WATCH OUT FOR (WOF)',
            accent: ClinicalColors.inkPrimary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _specialOrderCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Add Special Order...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        final t = _specialOrderCtrl.text.trim();
                        if (t.isEmpty) return;
                        setState(() {
                          _draft.specialOrders.add(t);
                          _specialOrderCtrl.clear();
                        });
                      },
                      child: const Text('+ Add'),
                    ),
                  ],
                ),
                if (_draft.specialOrders.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._draft.specialOrders.asMap().entries.map(
                        (e) => Row(
                          children: [
                            Expanded(child: Text('• ${e.value}')),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 15),
                              onPressed: () => setState(
                                  () => _draft.specialOrders.removeAt(e.key)),
                            ),
                          ],
                        ),
                      ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: _wofCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Watch Out For (WOF)',
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuilderCard extends StatelessWidget {
  final String title;
  final Color accent;
  final Widget child;

  const _BuilderCard({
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
TextEditingController _textCtrl(Object? value, {String fallback = ''}) {
  if (value == null) return TextEditingController(text: fallback);
  if (value is List) {
    final items = <String>[];
    for (final e in value) {
      final s = '$e'.trim();
      if (s.isNotEmpty) items.add(s);
    }
    return TextEditingController(text: items.isEmpty ? fallback : items.join(', '));
  }
  final s = '$value';
  return TextEditingController(text: s.isEmpty ? fallback : s);
}
final primary = Map<String, dynamic>.from(_draft.primarySurvey);
final secondary = Map<String, dynamic>.from(_draft.secondarySurvey);
final admission = Map<String, dynamic>.from(_draft.admission);
final nursing = Map<String, dynamic>.from(_draft.nursing);

_impressionCtrl = _textCtrl(_draft.workingImpression);
_coMgmtCtrl = _textCtrl(_draft.coManagement);
_airwayCtrl = _textCtrl(primary['airway']);
_breathingCtrl = _textCtrl(primary['breathing']);
_circulationCtrl = _textCtrl(primary['circulation']);
_disabilityCtrl = _textCtrl(primary['disability']);
_exposureCtrl = _textCtrl(primary['exposure']);

_symptomsCtrl = _textCtrl(secondary['symptoms']);
_allergiesCtrl = _textCtrl(secondary['allergies'], fallback: 'NKDA');
_medicationsCtrl = _textCtrl(secondary['medications']);
_pastHistoryCtrl = _textCtrl(secondary['past_history']);
_lastMealCtrl = _textCtrl(secondary['last_meal']);
_eventsCtrl = _textCtrl(secondary['events']);

_roomCtrl = _textCtrl(admission['room']);
_dispositionCtrl = _textCtrl(admission['disposition'], fallback: 'Admit');
_serviceCtrl = _textCtrl(admission['service']);

_o2SupportCtrl = _textCtrl(nursing['o2_support']);
_vitalsCtrl = _textCtrl(nursing['vitals']);
_dietCtrl = _textCtrl(nursing['diet']);
_activityCtrl = _textCtrl(nursing['activity']);
_wofCtrl = _textCtrl(_draft.wof);

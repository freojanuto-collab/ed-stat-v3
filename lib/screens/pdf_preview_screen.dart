import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_set_model.dart';
import '../theme/app_theme.dart';

enum _PdfLabUnit { poct, laboratory, radiology, respiratory }

class PdfPreviewScreen extends StatelessWidget {
  final String facilityTitle;
  final String patientName;
  final String ageSex;
  final String room;
  final double? weightKg;
  final double? egfrMlMin;
  final String dateTimeStr;
  final String doctorName;
  final String specialty;
  final String licenseNo;
  final String attendingEmPhysician;
  final String refusalNote;
  final DoctorOrderSet orderSet;
  final List<String> labUnitOrder;

  const PdfPreviewScreen({
    super.key,
    required this.facilityTitle,
    required this.patientName,
    required this.ageSex,
    required this.room,
    this.weightKg,
    this.egfrMlMin,
    required this.dateTimeStr,
    required this.doctorName,
    this.specialty = 'Emergency Medicine',
    required this.licenseNo,
    required this.attendingEmPhysician,
    this.refusalNote = '',
    required this.orderSet,
    this.labUnitOrder = const ['poct', 'laboratory', 'radiology', 'respiratory'],
  });

  String _formatHeadToToeSummary(Map<String, dynamic> secondary) {
    const labels = {
      'general': 'General',
      'neuro': 'Neuro/Psych',
      'heent': 'HEENT',
      'neck_cspine': 'Neck/C-spine',
      'respiratory': 'Respiratory',
      'cardiac': 'Cardiac',
      'abdomen': 'Abdomen',
      'pelvis': 'Pelvis',
      'gu_rectal': 'GU/Rectal',
      'msk': 'MSK',
      'skin': 'Skin',
    };

    final normalKeys = (secondary['head_to_toe_normal_systems'] ?? '')
        .toString()
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final normalText =
        normalKeys.map((k) => '${labels[k] ?? k} (N)').join(', ');
    final abnormalText =
        (secondary['head_to_toe_abnormal'] ?? '').toString().trim();

    final parts = <String>[
      if (normalText.isNotEmpty) 'Normal: $normalText',
      if (abnormalText.isNotEmpty) 'Abnormal/Positive (L/R): $abnormalText',
    ];
    return parts.join(' | ');
  }

  Map<String, _PdfLabUnit> _decodeLabOverrides() {
    final raw = (orderSet.secondarySurvey['lab_unit_overrides'] ?? '').trim();
    final map = <String, _PdfLabUnit>{};
    if (raw.isEmpty) return map;
    for (final part in raw.split('|')) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim().toUpperCase();
      final unitName = part.substring(idx + 1).trim().toLowerCase();
      for (final u in _PdfLabUnit.values) {
        if (u.name == unitName) {
          map[key] = u;
          break;
        }
      }
    }
    return map;
  }

  _PdfLabUnit _classifyLabUnitByKeyword(String item) {
    final s = item.trim().toUpperCase();
    if (s.contains('ECG') ||
        s.contains('POCUS') ||
        s.contains('PREGNANCY') ||
        s.contains('POCT')) {
      return _PdfLabUnit.poct;
    }
    if (s.contains('ABG') || s.contains('VBG') || s.contains('BLOOD GAS')) {
      return _PdfLabUnit.respiratory;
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
      return _PdfLabUnit.radiology;
    }
    return _PdfLabUnit.laboratory;
  }

  _PdfLabUnit _classifyLabUnit(String item, Map<String, _PdfLabUnit> overrides) {
    final override = overrides[item.trim().toUpperCase()];
    if (override != null) return override;
    return _classifyLabUnitByKeyword(item);
  }

  String _labUnitLabel(_PdfLabUnit unit) {
    switch (unit) {
      case _PdfLabUnit.poct:
        return 'POCT (Point of Care Testing)';
      case _PdfLabUnit.laboratory:
        return 'Laboratory Unit';
      case _PdfLabUnit.radiology:
        return 'Radiology Unit';
      case _PdfLabUnit.respiratory:
        return 'Respiratory Unit';
    }
  }

  List<_PdfLabUnit> _resolvedUnitOrder() {
    final ordered = <_PdfLabUnit>[];
    for (final raw in labUnitOrder) {
      switch (raw.trim().toLowerCase()) {
        case 'poct':
          ordered.add(_PdfLabUnit.poct);
          break;
        case 'laboratory':
        case 'lab':
          ordered.add(_PdfLabUnit.laboratory);
          break;
        case 'radiology':
        case 'imaging':
          ordered.add(_PdfLabUnit.radiology);
          break;
        case 'respiratory':
          ordered.add(_PdfLabUnit.respiratory);
          break;
      }
    }
    for (final unit in _PdfLabUnit.values) {
      if (!ordered.contains(unit)) ordered.add(unit);
    }
    return ordered;
  }

  bool _isRsiLine(String line) {
    final upper = line.trim().toUpperCase();
    return upper.startsWith('RSI:') ||
        upper.startsWith('RSI PRE-TREATMENT:') ||
        upper.startsWith('RSI INDUCTION:') ||
        upper.startsWith('RSI PARALYTIC:');
  }

  bool _isPostIntubationLine(String line) {
    final upper = line.trim().toUpperCase();
    return upper.startsWith('POST-INTUB:') ||
        upper.startsWith('POST-INTUBATION') ||
        upper.startsWith('PRE-INTUBATION:') ||
        upper.startsWith('ETT PLACEMENT:') ||
        upper.startsWith('VENT & AIRWAY CARE:') ||
        upper.startsWith('STRESS ULCER PROPHYLAXIS:');
  }

  String _stripOrderTag(String line) {
    return line
        .replaceFirst(RegExp(r'^RSI:\s*', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^POST-INTUB:\s*', caseSensitive: false), '')
        .trim();
  }

  String _resolveWeight(String raw) {
    return DoctorOrderSet.resolveWeightTokens(raw, weightKg);
  }

  String _cleanNumber(double value) {
    return value % 1 == 0 ? value.toInt().toString() : value.toString();
  }

  String _cleanSymptomsText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toLowerCase().startsWith('built from local standing template')) {
      return '';
    }
    return trimmed;
  }

  String _resolveRefusalNote(String dispositionText) {
    if (refusalNote.trim().isNotEmpty) {
      return refusalNote.trim();
    }
    final fromMap = (orderSet.secondarySurvey['refusal_note'] ?? '').trim();
    if (fromMap.isNotEmpty) {
      return fromMap;
    }
    final typesRaw = (orderSet.secondarySurvey['refusal_types'] ?? '').trim();
    if (typesRaw.isNotEmpty) {
      final tags = typesRaw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .join(' / ');
      return '[$tags] Patient declined treatment after risks and benefits were explained. Verbalized understanding and maintained refusal. Watcher notified, education reinforced and questions addressed.';
    }
    if (dispositionText.toUpperCase() == 'HAMA') {
      return '[HAMA] Patient declined treatment after risks and benefits were explained. Verbalized understanding and maintained refusal. Watcher notified, education reinforced and questions addressed.';
    }
    return '';
  }

  Future<Uint8List> _buildPdf(PdfPageFormat format) async {
    final doc = pw.Document();

    final titleText = facilityTitle.trim().isEmpty
        ? 'DOCTORS ORDER'
        : facilityTitle.trim().toUpperCase();
    final dispositionText = (orderSet.admission['disposition'] ?? '').trim();
    final heightText = (orderSet.admission['height_cm'] ?? '').trim();
    final roomText = room.trim().isEmpty
        ? (orderSet.admission['room'] ?? '').trim()
        : room.trim();

    final resolvedSpecialty =
        (orderSet.admission['doctor_specialty'] ?? '').trim().isNotEmpty
            ? orderSet.admission['doctor_specialty']!.trim()
            : specialty.trim();

    final rsiMeds = orderSet.statMedications
        .where(_isRsiLine)
        .map((e) => _resolveWeight(_stripOrderTag(e)))
        .toList();
    final generalStatMeds = orderSet.statMedications
        .where((e) => !_isRsiLine(e))
        .map(_resolveWeight)
        .toList();

    final postIntubCare = orderSet.specialOrders
        .where(_isPostIntubationLine)
        .map((e) => _resolveWeight(_stripOrderTag(e)))
        .toList();
    final postIntubMeds = orderSet.maintenanceMedications
        .where(_isPostIntubationLine)
        .map((e) => _resolveWeight(_stripOrderTag(e)))
        .toList();

    final generalMaintMeds = orderSet.maintenanceMedications
        .where((e) => !_isPostIntubationLine(e))
        .map(_resolveWeight)
        .toList();
    final generalSpecialOrders = orderSet.specialOrders
        .where((e) => !_isPostIntubationLine(e))
        .map(_resolveWeight)
        .toList();

    final labOverrides = _decodeLabOverrides();
    final groupedLabs = <_PdfLabUnit, List<String>>{
      for (final u in _PdfLabUnit.values) u: <String>[],
    };
    for (final rawLab in orderSet.labsSelected) {
      final lab = rawLab.trim();
      if (lab.isEmpty) continue;
      groupedLabs[_classifyLabUnit(lab, labOverrides)]!.add(lab);
    }
    final orderedUnits = _resolvedUnitOrder();

    final wtDisplay = weightKg != null && weightKg! > 0
        ? '${_cleanNumber(weightKg!)} kg'
        : '____ kg';
    final htDisplay = heightText.isNotEmpty ? '$heightText cm' : '____ cm';
    final egfrDisplay = egfrMlMin != null && egfrMlMin! > 0
        ? '${_cleanNumber(egfrMlMin!)} mL/min'
        : '';

    final symptomsClean =
        _cleanSymptomsText(orderSet.secondarySurvey['symptoms'] ?? '');
    final headToToeSummary = _formatHeadToToeSummary(orderSet.secondarySurvey);
    final prevLabsText =
        (orderSet.secondarySurvey['previous_labs'] ?? '').trim();
    final effectiveRefusalNote = _resolveRefusalNote(dispositionText);

    pw.Widget sectionHeader(String text) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 5, bottom: 2),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );
    }

    pw.Widget bulletLine(String text, {bool bold = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(left: 4, bottom: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '- ',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                text,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      );
    }

    pw.Widget physicianSignatureBlock(
        {pw.Alignment alignment = pw.Alignment.centerLeft}) {
      final displayDoc = doctorName.trim().isEmpty
          ? '____________________________'
          : doctorName.trim().toUpperCase();
      final displaySpec = resolvedSpecialty.isEmpty
          ? 'Emergency Medicine'
          : resolvedSpecialty;
      final displayLic =
          licenseNo.trim().isEmpty ? '________' : licenseNo.trim();

      return pw.Align(
        alignment: alignment,
        child: pw.Column(
          crossAxisAlignment: alignment == pw.Alignment.centerRight
              ? pw.CrossAxisAlignment.center
              : pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              displayDoc,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              displaySpec,
              style: const pw.TextStyle(fontSize: 8),
            ),
            pw.Text(
              'PRC License No. $displayLic',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(20),
        build: (pw.Context context) {
          return [
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 1.2),
              ),
              padding: const pw.EdgeInsets.all(8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        titleText,
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'TRIAGE: ${orderSet.triageCategory.toUpperCase()}',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  pw.Divider(height: 8, thickness: 1),
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        flex: 3,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'PATIENT NAME: ${patientName.trim().isEmpty ? "____________________________" : patientName.trim()}',
                              style: pw.TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: pw.FontWeight.bold),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'AGE / SEX: ${ageSex.trim().isEmpty ? "____________" : ageSex.trim()}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                            if (egfrDisplay.isNotEmpty) ...[
                              pw.SizedBox(height: 3),
                              pw.Text(
                                'eGFR: $egfrDisplay',
                                style: const pw.TextStyle(fontSize: 9),
                              ),
                            ],
                          ],
                        ),
                      ),
                      pw.Expanded(
                        flex: 2,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text(
                              'WT: $wtDisplay   |   HT: $htDisplay',
                              style: pw.TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: pw.FontWeight.bold),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'ROOM / UNIT: ${roomText.isEmpty ? "________" : roomText}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'DISPOSITION: ${dispositionText.isEmpty ? "________" : dispositionText.toUpperCase()}',
                              style: pw.TextStyle(
                                  fontSize: 9, fontWeight: pw.FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.Table(
              border: pw.TableBorder.all(width: 1),
              columnWidths: const {
                0: pw.FixedColumnWidth(72),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(3),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        'DATE &\nTIME',
                        style: pw.TextStyle(
                            fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        'PROGRESS NOTES / ASSESSMENT',
                        style: pw.TextStyle(
                            fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        'DOCTORS ORDERS',
                        style: pw.TextStyle(
                            fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        dateTimeStr,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (orderSet.highRiskRedSigns.isNotEmpty) ...[
                            pw.Text(
                              'HIGH-RISK RED SIGNS:',
                              style: pw.TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: pw.FontWeight.bold),
                            ),
                            bulletLine(orderSet.highRiskRedSigns.join(', '),
                                bold: true),
                            pw.SizedBox(height: 3),
                          ],
                          sectionHeader('1. PRIMARY SURVEY (ABCDE):'),
                          bulletLine(
                              'A: ${orderSet.primarySurvey["airway"] ?? ""}'),
                          bulletLine(
                              'B: ${orderSet.primarySurvey["breathing"] ?? ""}'),
                          bulletLine(
                              'C: ${orderSet.primarySurvey["circulation"] ?? ""}'),
                          bulletLine(
                              'D: ${orderSet.primarySurvey["disability"] ?? ""}'),
                          bulletLine(
                              'E: ${orderSet.primarySurvey["exposure"] ?? ""}'),
                          sectionHeader('2. SECONDARY SURVEY (SAMPLE HISTORY):'),
                          if (symptomsClean.isNotEmpty)
                            bulletLine('S: $symptomsClean'),
                          bulletLine(
                              'A: ${(orderSet.secondarySurvey["allergies"] ?? "").trim().isEmpty ? "NKDA" : orderSet.secondarySurvey["allergies"]}'),
                          if ((orderSet.secondarySurvey['medications'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'M: ${orderSet.secondarySurvey["medications"]}'),
                          if ((orderSet.secondarySurvey['past_history'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'P: ${orderSet.secondarySurvey["past_history"]}'),
                          if ((orderSet.secondarySurvey['last_meal'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'L: ${orderSet.secondarySurvey["last_meal"]}'),
                          if ((orderSet.secondarySurvey['events'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'E: ${orderSet.secondarySurvey["events"]}'),
                          if (headToToeSummary.isNotEmpty)
                            bulletLine('Head-to-Toe: $headToToeSummary'),
                          sectionHeader(
                              '3. PREVIOUS LABORATORIES & IMAGING:'),
                          bulletLine(
                            prevLabsText.isEmpty
                                ? 'None / Pending'
                                : prevLabsText,
                          ),
                          sectionHeader('4. DIAGNOSIS:'),
                          bulletLine(
                            orderSet.workingImpression.trim().isEmpty
                                ? '________________________'
                                : orderSet.workingImpression.trim(),
                            bold: true,
                          ),
                          if (orderSet.reassessmentNote.trim().isNotEmpty) ...[
                            sectionHeader('REASSESSMENT:'),
                            bulletLine(orderSet.reassessmentNote.trim()),
                          ],
                          if (effectiveRefusalNote.isNotEmpty) ...[
                            sectionHeader(
                                '5. REFUSAL OF TREATMENT / HAMA / DNR / DNI:'),
                            bulletLine(effectiveRefusalNote, bold: true),
                          ],
                          pw.SizedBox(height: 14),
                          physicianSignatureBlock(
                              alignment: pw.Alignment.centerLeft),
                        ],
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (effectiveRefusalNote.isNotEmpty) ...[
                            sectionHeader(
                                'CODE STATUS / TREATMENT REFUSAL DIRECTIVE:'),
                            bulletLine(effectiveRefusalNote, bold: true),
                          ],
                          sectionHeader('ADMISSION & NURSING CARE:'),
                          bulletLine(orderSet.admission['consent'] ??
                              'Please secure consent for admission and care.'),
                          if (attendingEmPhysician.trim().isNotEmpty)
                            bulletLine(
                              'Admitting Physician / Service: ${attendingEmPhysician.trim()}',
                              bold: true,
                            )
                          else if ((orderSet.admission['service'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(orderSet.admission['service']!.trim()),
                          if (dispositionText.isNotEmpty)
                            bulletLine('Disposition: $dispositionText'),
                          if ((orderSet.admission['diet'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine('Diet: ${orderSet.admission["diet"]}'),
                          if ((orderSet.admission['activity'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'Activity: ${orderSet.admission["activity"]}'),
                          if ((orderSet.nursing['o2_support'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                              'O2 / Respiratory: ${orderSet.nursing["o2_support"]}',
                              bold: true,
                            ),
                          if ((orderSet.nursing['vitals'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'Monitoring & I&O: ${orderSet.nursing["vitals"]}'),
                          if (orderSet.labsSelected.isNotEmpty) ...[
                            sectionHeader('LABORATORY & IMAGING:'),
                            ...orderedUnits.asMap().entries.where((e) {
                              final items = groupedLabs[e.value] ?? const [];
                              return items.isNotEmpty;
                            }).map((e) {
                              final unit = e.value;
                              final items = groupedLabs[unit]!;
                              return bulletLine(
                                '${e.key + 1}. ${_labUnitLabel(unit)}: ${items.join(', ')}',
                              );
                            }),
                          ],
                          if (rsiMeds.isNotEmpty) ...[
                            sectionHeader(
                                'RAPID SEQUENCE INTUBATION (RSI) MEDICATIONS:'),
                            ...rsiMeds.map((m) => bulletLine(m, bold: true)),
                          ],
                          if (generalStatMeds.isNotEmpty) ...[
                            sectionHeader('STAT MEDICATIONS:'),
                            ...generalStatMeds
                                .map((m) => bulletLine(m, bold: true)),
                          ],
                          if (orderSet.ivFluids.isNotEmpty) ...[
                            sectionHeader('IV FLUIDS:'),
                            ...orderSet.ivFluids
                                .map((iv) => bulletLine(_resolveWeight(iv))),
                          ],
                          if (postIntubCare.isNotEmpty ||
                              postIntubMeds.isNotEmpty) ...[
                            sectionHeader('POST-INTUBATION ORDERS:'),
                            ...postIntubCare.map((c) => bulletLine(c)),
                            ...postIntubMeds
                                .map((m) => bulletLine(m, bold: true)),
                          ],
                          if (generalMaintMeds.isNotEmpty) ...[
                            sectionHeader('MAINTENANCE / PRN MEDICATIONS:'),
                            ...generalMaintMeds.map((m) => bulletLine(m)),
                          ],
                          if (generalSpecialOrders.isNotEmpty) ...[
                            sectionHeader('SPECIAL ORDERS:'),
                            ...generalSpecialOrders.map((s) => bulletLine(s)),
                          ],
                          if (orderSet.wof.trim().isNotEmpty) ...[
                            sectionHeader('WATCH OUT FOR (WOF):'),
                            bulletLine(orderSet.wof.trim(), bold: true),
                          ],
                          if (orderSet.referrals.trim().isNotEmpty) ...[
                            sectionHeader('REFERRALS:'),
                            bulletLine(orderSet.referrals.trim()),
                          ],
                          if (orderSet.coManagement.trim().isNotEmpty) ...[
                            sectionHeader('CO-MANAGEMENT:'),
                            bulletLine(orderSet.coManagement.trim(),
                                bold: true),
                          ],
                          if (orderSet.attendingInformedChecked) ...[
                            pw.SizedBox(height: 4),
                            bulletLine(
                              'Attending Physician Dr. ${orderSet.attendingInformedName.trim().isEmpty ? "______________" : orderSet.attendingInformedName.trim()} informed at ${orderSet.attendingInformedTime.trim().isEmpty ? "____:____" : orderSet.attendingInformedTime.trim()}.',
                              bold: true,
                            ),
                          ],
                          pw.SizedBox(height: 16),
                          physicianSignatureBlock(
                              alignment: pw.Alignment.centerRight),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  @override
  Widget build(BuildContext context) {
    final safeName = patientName.trim().isEmpty
        ? 'Doctors_Order'
        : patientName.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor Order Print & PDF Preview'),
        backgroundColor: ClinicalColors.inkPrimary,
        foregroundColor: Colors.white,
      ),
      body: PdfPreview(
        pdfFileName: '${safeName}_ED_STAT.pdf',
        canChangePageFormat: true,
        canChangeOrientation: false,
        canDebug: false,
        initialPageFormat: PdfPageFormat.a4,
        build: _buildPdf,
      ),
    );
  }
}

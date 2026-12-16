import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_set_model.dart';
import '../theme/app_theme.dart';

class PdfPreviewScreen extends StatelessWidget {
  final String facilityTitle;
  final String patientName;
  final String ageSex;
  final String room;
  final double? weightKg;
  final double? egfrMlMin;
  final String dateTimeStr;
  final String doctorName;
  final String licenseNo;
  final String attendingEmPhysician;
  final DoctorOrderSet orderSet;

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
    required this.licenseNo,
    required this.attendingEmPhysician,
    required this.orderSet,
  });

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

    final wtDisplay =
        weightKg != null && weightKg! > 0 ? '${_cleanNumber(weightKg!)} kg' : '____ kg';
    final htDisplay = heightText.isNotEmpty ? '$heightText cm' : '____ cm';
    final egfrDisplay = egfrMlMin != null && egfrMlMin! > 0
        ? '${_cleanNumber(egfrMlMin!)} mL/min'
        : '';

    pw.Widget sectionHeader(String text) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );
    }

    pw.Widget bulletLine(String text, {bool bold = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(left: 6, bottom: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '- ',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                text,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return [
            // Top Header Box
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

            // Two-column Doctor's Order Table
            pw.Table(
              border: pw.TableBorder.all(width: 1),
              columnWidths: const {
                0: pw.FixedColumnWidth(92),
                1: pw.FlexColumnWidth(1),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        'DATE / TIME',
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        'PROGRESS NOTES & DOCTORS ORDERS',
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold),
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
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (orderSet.highRiskRedSigns.isNotEmpty) ...[
                            pw.Text(
                              'HIGH-RISK RED SIGNS: ${orderSet.highRiskRedSigns.join(", ")}',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                          ],

                          // Primary & Secondary Survey Summary
                          sectionHeader('CLINICAL ASSESSMENT & IMPRESSION:'),
                          if (orderSet.workingImpression.trim().isNotEmpty)
                            bulletLine(
                              'Working Impression: ${orderSet.workingImpression.trim()}',
                              bold: true,
                            ),
                          bulletLine(
                              'Airway: ${orderSet.primarySurvey["airway"] ?? ""}'),
                          bulletLine(
                              'Breathing: ${orderSet.primarySurvey["breathing"] ?? ""}'),
                          bulletLine(
                              'Circulation: ${orderSet.primarySurvey["circulation"] ?? ""}'),
                          bulletLine(
                              'Disability: ${orderSet.primarySurvey["disability"] ?? ""}'),
                          bulletLine(
                              'Exposure: ${orderSet.primarySurvey["exposure"] ?? ""}'),
                          if ((orderSet.secondarySurvey['symptoms'] ?? '')
                                  .trim()
                                  .isNotEmpty ||
                              (orderSet.secondarySurvey['allergies'] ?? '')
                                  .trim()
                                  .isNotEmpty)
                            bulletLine(
                              'SAMPLE: S: ${orderSet.secondarySurvey["symptoms"] ?? ""} | A: ${orderSet.secondarySurvey["allergies"] ?? "NKDA"} | M: ${orderSet.secondarySurvey["medications"] ?? ""} | P: ${orderSet.secondarySurvey["past_history"] ?? ""}',
                            ),

                          // Admission, Diet, Activity, O2 & Monitoring
                          sectionHeader('ADMISSION & NURSING CARE:'),
                          bulletLine(
                              orderSet.admission['consent'] ??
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
                              'O2 / Respiratory Support: ${orderSet.nursing["o2_support"]}',
                              bold: true,
                            ),
                          if ((orderSet.nursing['vitals'] ?? '')
                              .trim()
                              .isNotEmpty)
                            bulletLine(
                                'Monitoring & I&O: ${orderSet.nursing["vitals"]}'),

                          // Labs & Imaging
                          if (orderSet.labsSelected.isNotEmpty) ...[
                            sectionHeader('LABORATORY & IMAGING:'),
                            bulletLine(orderSet.labsSelected.join(', ')),
                          ],

                          // Separated RSI Medications Block
                          if (rsiMeds.isNotEmpty) ...[
                            sectionHeader(
                                'RAPID SEQUENCE INTUBATION (RSI) MEDICATIONS:'),
                            ...rsiMeds.map((m) => bulletLine(m, bold: true)),
                          ],

                          // General STAT Medications
                          if (generalStatMeds.isNotEmpty) ...[
                            sectionHeader('STAT MEDICATIONS:'),
                            ...generalStatMeds
                                .map((m) => bulletLine(m, bold: true)),
                          ],

                          // IV Fluids
                          if (orderSet.ivFluids.isNotEmpty) ...[
                            sectionHeader('IV FLUIDS:'),
                            ...orderSet.ivFluids
                                .map((iv) => bulletLine(_resolveWeight(iv))),
                          ],

                          // Separated Post-Intubation Orders Block
                          if (postIntubCare.isNotEmpty ||
                              postIntubMeds.isNotEmpty) ...[
                            sectionHeader('POST-INTUBATION ORDERS:'),
                            ...postIntubCare.map((c) => bulletLine(c)),
                            ...postIntubMeds
                                .map((m) => bulletLine(m, bold: true)),
                          ],

                          // Maintenance / PRN Medications
                          if (generalMaintMeds.isNotEmpty) ...[
                            sectionHeader('MAINTENANCE / PRN MEDICATIONS:'),
                            ...generalMaintMeds.map((m) => bulletLine(m)),
                          ],

                          // Special Orders & Reassessment
                          if (generalSpecialOrders.isNotEmpty ||
                              orderSet.reassessmentNote.trim().isNotEmpty) ...[
                            sectionHeader('SPECIAL ORDERS:'),
                            ...generalSpecialOrders.map((s) => bulletLine(s)),
                            if (orderSet.reassessmentNote.trim().isNotEmpty)
                              bulletLine(
                                  'Reassessment: ${orderSet.reassessmentNote.trim()}'),
                          ],

                          // Watch Out For (WOF) & Referrals
                          if (orderSet.wof.trim().isNotEmpty) ...[
                            sectionHeader('WATCH OUT FOR (WOF):'),
                            bulletLine(orderSet.wof.trim(), bold: true),
                          ],
                          if (orderSet.referrals.trim().isNotEmpty) ...[
                            sectionHeader('REFERRALS:'),
                            bulletLine(orderSet.referrals.trim()),
                          ],

                          // Co-Management & Attending Notification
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

                          // Physician Signature Block
                          pw.SizedBox(height: 18),
                          pw.Align(
                            alignment: pw.Alignment.centerRight,
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                pw.Text(
                                  doctorName.trim().isEmpty
                                      ? '______________________________'
                                      : doctorName.trim().toUpperCase(),
                                  style: pw.TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.Text(
                                  'Ordering Physician • PRC License No. ${licenseNo.trim().isEmpty ? "________" : licenseNo.trim()}',
                                  style: const pw.TextStyle(fontSize: 8.5),
                                ),
                              ],
                            ),
                          ),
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

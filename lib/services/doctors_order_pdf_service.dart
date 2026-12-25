import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/order_set_model.dart';

class DoctorsOrderPdfService {
  static String _formatHeadToToeSummary(Map<String, dynamic> secondary) {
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

  static Future<Uint8List> buildDoctorsOrderPdf({
    required String facilityTitle,
    required String patientName,
    required String ageSex,
    required String room,
    required double? weightKg,
    required String dateTimeStr,
    required String doctorName,
    required String licenseNo,
    required String attendingEmPhysician,
    required DoctorOrderSet orderSet,
  }) async {
    final pdf = pw.Document();
    String w(String raw) => DoctorOrderSet.resolveWeightTokens(raw, weightKg);

    final infName = orderSet.attendingInformedName.trim().isEmpty
        ? "______________________"
        : orderSet.attendingInformedName.trim();
    final infTime = orderSet.attendingInformedTime.trim().isEmpty
        ? "________"
        : orderSet.attendingInformedTime.trim();
    final headToToeSummary = _formatHeadToToeSummary(orderSet.secondarySurvey);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 1.2),
            ),
            padding: const pw.EdgeInsets.all(8),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      facilityTitle.isEmpty
                          ? "DOCTOR'S ORDER"
                          : facilityTitle.toUpperCase(),
                      style: pw.TextStyle(
                          fontSize: 13, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      "TRIAGE: ${orderSet.triageCategory.toUpperCase()}",
                      style: pw.TextStyle(
                          fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
                pw.Divider(thickness: 1),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("NAME: $patientName",
                        style: pw.TextStyle(
                            fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                    pw.Text("AGE/SEX: $ageSex",
                        style: const pw.TextStyle(fontSize: 9.5)),
                    pw.Text("WT: ${weightKg ?? '___'} kg",
                        style: pw.TextStyle(
                            fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.SizedBox(height: 4),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("DATE & TIME: $dateTimeStr",
                        style: const pw.TextStyle(fontSize: 9.5)),
                    pw.Text("ROOM / UNIT: $room",
                        style: const pw.TextStyle(fontSize: 9.5)),
                  ],
                ),
                if (orderSet.highRiskRedSigns.isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text(
                    "HIGH-RISK RED SIGNS: ${orderSet.highRiskRedSigns.join(' | ')}",
                    style: pw.TextStyle(
                        fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                  ),
                ],
                if (orderSet.coManagement.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text("CO-MANAGEMENT: ${orderSet.coManagement.trim()}",
                      style: pw.TextStyle(
                          fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                ],
                if (attendingEmPhysician.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text("ATTENDING EM PHYSICIAN: $attendingEmPhysician",
                      style: pw.TextStyle(
                          fontSize: 9, fontWeight: pw.FontWeight.bold)),
                ],
              ],
            ),
          ),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.black, width: 1),
            columnWidths: {
              0: const pw.FlexColumnWidth(3.6),
              1: const pw.FlexColumnWidth(6.4),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text("PROGRESS NOTE / ASSESSMENT",
                        style: pw.TextStyle(
                            fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text("DOCTOR'S ORDER",
                        style: pw.TextStyle(
                            fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text("PRIMARY SURVEY (ABCDE):",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        pw.Text(
                            "A (Airway): ${orderSet.primarySurvey['airway'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "B (Breathing): ${orderSet.primarySurvey['breathing'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "C (Circulation): ${orderSet.primarySurvey['circulation'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "D (Disability): ${orderSet.primarySurvey['disability'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "E (Exposure): ${orderSet.primarySurvey['exposure'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.SizedBox(height: 8),
                        pw.Text("SECONDARY SURVEY & HISTORY:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        pw.Text(
                            "S (HPI/Sx): ${orderSet.secondarySurvey['symptoms'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "A (Allergies): ${orderSet.secondarySurvey['allergies'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "M (Meds): ${orderSet.secondarySurvey['medications'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "P (PMH/ROS/PE): ${orderSet.secondarySurvey['past_history'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "L (Last Meal): ${orderSet.secondarySurvey['last_meal'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(
                            "E (Events): ${orderSet.secondarySurvey['events'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8)),
                        if (headToToeSummary.isNotEmpty) ...[
                          pw.SizedBox(height: 4),
                          pw.Text(
                            "Head-to-Toe: $headToToeSummary",
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ],
                        if (orderSet.reassessmentNote.trim().isNotEmpty) ...[
                          pw.SizedBox(height: 8),
                          pw.Text("REASSESSMENT / RESPONSE TO CARE:",
                              style: pw.TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: pw.FontWeight.bold)),
                          pw.Text(orderSet.reassessmentNote,
                              style: const pw.TextStyle(fontSize: 8)),
                        ],
                        pw.SizedBox(height: 10),
                        pw.Text("WORKING IMPRESSION:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        pw.Text(orderSet.workingImpression,
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(orderSet.admission['consent'] ?? '',
                            style: const pw.TextStyle(fontSize: 8.5)),
                        pw.Text(orderSet.admission['service'] ?? '',
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        if (orderSet.coManagement.trim().isNotEmpty)
                          pw.Text(
                              "CO-MANAGEMENT: ${orderSet.coManagement.trim()}",
                              style: pw.TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: pw.FontWeight.bold)),
                        pw.Text(
                            "DISPOSITION: ${orderSet.admission['disposition'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8.5)),
                        pw.Text("DIET: ${orderSet.admission['diet'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8.5)),
                        pw.Text(
                            "ACTIVITY: ${orderSet.admission['activity'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8.5)),
                        pw.SizedBox(height: 5),
                        pw.Text(
                            "O2 SUPPORT: ${orderSet.nursing['o2_support'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8.5)),
                        pw.Text(
                            "VITALS: ${orderSet.nursing['vitals'] ?? ''} | NEURO: ${orderSet.nursing['neuro_vs'] ?? ''} | I&O: ${orderSet.nursing['io_monitoring'] ?? ''}",
                            style: const pw.TextStyle(fontSize: 8.5)),
                        pw.SizedBox(height: 5),
                        pw.Text("IV FLUIDS:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        ...orderSet.ivFluids.map((iv) => pw.Text("• ${w(iv)}",
                            style: const pw.TextStyle(fontSize: 8))),
                        pw.SizedBox(height: 5),
                        pw.Text("LABORATORY / IMAGING:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        pw.Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          children: orderSet.labsSelected
                              .map((lab) => pw.Text("[X] $lab",
                                  style: const pw.TextStyle(fontSize: 8)))
                              .toList(),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text("STAT MEDICATIONS:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        ...orderSet.statMedications.map((m) => pw.Text(w(m),
                            style: const pw.TextStyle(fontSize: 8))),
                        pw.SizedBox(height: 6),
                        pw.Text("MAINTENANCE / PRN MEDICATIONS:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        ...orderSet.maintenanceMedications.map((m) => pw.Text(
                            w(m),
                            style: const pw.TextStyle(fontSize: 8))),
                        pw.SizedBox(height: 6),
                        pw.Text("SPECIAL ORDERS:",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        ...orderSet.specialOrders.map((s) => pw.Text("• ${w(s)}",
                            style: const pw.TextStyle(fontSize: 8))),
                        pw.SizedBox(height: 4),
                        pw.Text("WOF: ${orderSet.wof}",
                            style: pw.TextStyle(
                                fontSize: 8, fontWeight: pw.FontWeight.bold)),
                        pw.Text("REFER: ${orderSet.referrals}",
                            style: const pw.TextStyle(fontSize: 8)),
                        if (orderSet.attendingInformedChecked) ...[
                          pw.SizedBox(height: 8),
                          pw.Text(
                            "Attending Physician Dr. $infName informed at $infTime",
                            style: pw.TextStyle(
                                fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                        pw.SizedBox(height: 14),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            if (attendingEmPhysician.trim().isNotEmpty)
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.center,
                                children: [
                                  pw.Text("__________________________",
                                      style: const pw.TextStyle(fontSize: 8)),
                                  pw.Text(attendingEmPhysician.toUpperCase(),
                                      style: pw.TextStyle(
                                          fontSize: 8.5,
                                          fontWeight: pw.FontWeight.bold)),
                                  pw.Text("Attending EM Physician",
                                      style: const pw.TextStyle(fontSize: 8)),
                                ],
                              )
                            else
                              pw.SizedBox(),
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                pw.Text("______________________________",
                                    style: const pw.TextStyle(fontSize: 8.5)),
                                pw.Text(doctorName.toUpperCase(),
                                    style: pw.TextStyle(
                                        fontSize: 9,
                                        fontWeight: pw.FontWeight.bold)),
                                pw.Text("License No.: $licenseNo",
                                    style: const pw.TextStyle(fontSize: 8.5)),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }
}

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../models/order_set_model.dart';
import '../services/clinical_safety_service.dart';
import '../services/doctors_order_pdf_service.dart';
import '../theme/app_theme.dart';

class PdfPreviewScreen extends StatefulWidget {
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
    required this.weightKg,
    this.egfrMlMin,
    required this.dateTimeStr,
    required this.doctorName,
    required this.licenseNo,
    required this.attendingEmPhysician,
    required this.orderSet,
  });

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  bool _disclaimerAccepted = false;
  late List<SafetyAlert> _alerts;

  @override
  void initState() {
    super.initState();
    _alerts = ClinicalSafetyService.auditOrderBeforePrint(
      orderSet: widget.orderSet,
      weightKg: widget.weightKg,
      egfrMlMin: widget.egfrMlMin,
    );
  }

  Future<Uint8List> _generatePdf() {
    return DoctorsOrderPdfService.buildDoctorsOrderPdf(
      facilityTitle: widget.facilityTitle,
      patientName: widget.patientName,
      ageSex: widget.ageSex,
      room: widget.room,
      weightKg: widget.weightKg,
      dateTimeStr: widget.dateTimeStr,
      doctorName: widget.doctorName,
      licenseNo: widget.licenseNo,
      attendingEmPhysician: widget.attendingEmPhysician,
      orderSet: widget.orderSet,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Preview: ${widget.patientName.isEmpty ? "Doctor's Order" : widget.patientName}',
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: ClinicalColors.subtleBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_alerts.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: ClinicalColors.emergencyRed.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ClinicalColors.emergencyRed),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MEDICATION GUARDRAILS (DOSE, ROUTE, WEIGHT & AKI/CKD eGFR):',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: ClinicalColors.emergencyRed,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ..._alerts.map((a) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('[${a.category}] ${a.title}: ${a.detail}',
                                      style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600)),
                                  if (a.suggestedAdjustment.isNotEmpty)
                                    Text(
                                      '   Guardrail: ${a.suggestedAdjustment}',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: ClinicalColors.normalGreen,
                                          fontWeight: FontWeight.w600),
                                    ),
                                ],
                              ),
                            )),
                      ],
                    ),
                  ),
                ],
                const Text(
                  'DISCLAIMER: ED-STAT is a manual clinical ordering & dosing aid. Always verify dose, route, patient weight (kg), and AKI/CKD eGFR dose adjustments before signing.',
                  style: TextStyle(fontSize: 11),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: ClinicalColors.normalGreen,
                  value: _disclaimerAccepted,
                  onChanged: (v) =>
                      setState(() => _disclaimerAccepted = v ?? false),
                  title: const Text(
                    'I verified dose, route, weight cross-check, and AKI/CKD eGFR adjustments.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PdfPreview(
              build: (_) => _generatePdf(),
              allowPrinting: _disclaimerAccepted,
              allowSharing: _disclaimerAccepted,
              canChangeOrientation: false,
              canChangePageFormat: false,
              pdfFileName:
                  'Doctors_Order_${widget.patientName.isEmpty ? "Patient" : widget.patientName.replaceAll(" ", "_")}.pdf',
            ),
          ),
        ],
      ),
    );
  }
}

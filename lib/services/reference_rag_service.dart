import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../models/medication_model.dart';
import '../models/order_set_model.dart';
import '../models/reference_chunk_model.dart';
import 'local_db_service.dart';

class DoctorsNoteExtractionResult {
  final DoctorOrderSet orderSet;
  final String culledFreeTypeDraft;

  DoctorsNoteExtractionResult({
    required this.orderSet,
    required this.culledFreeTypeDraft,
  });
}

class ReferenceRagService {
  static Future<int> ingestLocalFile(File file) async {
    final fileName = file.uri.pathSegments.last;
    final ext = fileName.split('.').last.toLowerCase();
    final chunks = <ReferenceChunk>[];
    const uuid = Uuid();

    if (ext == 'pdf') {
      final bytes = await file.readAsBytes();
      final extractedPages = _extractTextFromPdfBytes(bytes);
      for (int i = 0; i < extractedPages.length; i++) {
        final txt = extractedPages[i].trim();
        if (txt.isNotEmpty) {
          chunks.add(ReferenceChunk(
            id: uuid.v4(),
            sourceFileName: fileName,
            pageOrSection: i + 1,
            content: txt,
          ));
        }
      }
      if (chunks.isEmpty) {
        chunks.add(ReferenceChunk(
          id: uuid.v4(),
          sourceFileName: fileName,
          pageOrSection: 1,
          content:
              'PDF document "$fileName" indexed. (Scanned image-only PDFs may require OCR text export for full keyword matching).',
        ));
      }
    } else {
      final rawText = await file.readAsString();
      final sections = rawText.split(RegExp(r'\n(?=##+ )'));
      for (int i = 0; i < sections.length; i++) {
        final sec = sections[i].trim();
        if (sec.isNotEmpty) {
          chunks.add(ReferenceChunk(
            id: uuid.v4(),
            sourceFileName: fileName,
            pageOrSection: i + 1,
            content: sec,
          ));
        }
      }
    }

    await LocalDbService.addReferenceChunks(chunks);
    return chunks.length;
  }

  static String extractTextFromBytes(Uint8List bytes, String fileName) {
    if (fileName.toLowerCase().endsWith('.pdf')) {
      final pages = _extractTextFromPdfBytes(bytes);
      if (pages.isNotEmpty) return pages.join('\n\n');
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  static List<String> _extractTextFromPdfBytes(Uint8List bytes) {
    final raw = latin1.decode(bytes, allowInvalid: true);
    final buffer = StringBuffer();

    final btMatches = RegExp(r'BT(.*?)ET', dotAll: true).allMatches(raw);
    for (final block in btMatches) {
      final content = block.group(1) ?? '';
      final strMatches =
          RegExp(r'\(([^()\\]*(?:\\.[^()\\]*)*)\)').allMatches(content);
      for (final m in strMatches) {
        final token = (m.group(1) ?? '')
            .replaceAll(r'\(', '(')
            .replaceAll(r'\)', ')')
            .replaceAll(r'\n', '\n')
            .replaceAll(r'\r', ' ');
        if (token.trim().isNotEmpty) {
          buffer.write('$token ');
        }
      }
      buffer.writeln();
    }

    final fullText = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (fullText.isEmpty) return [];

    final pages = <String>[];
    for (int i = 0; i < fullText.length; i += 1800) {
      final end = (i + 1800 < fullText.length) ? i + 1800 : fullText.length;
      pages.add(fullText.substring(i, end));
    }
    return pages;
  }

  static Future<List<ReferenceChunk>> searchRelevantChunks(String queryText) async {
    final all = await LocalDbService.getReferenceChunks();
    if (all.isEmpty) return [];

    final keywords = queryText
        .toLowerCase()
        .split(RegExp(r'\W+'))
        .where((w) => w.length > 2)
        .toSet();

    final scored = <MapEntry<ReferenceChunk, int>>[];
    for (final chunk in all) {
      final lower = chunk.content.toLowerCase();
      int score = 0;
      for (final kw in keywords) {
        if (lower.contains(kw)) score += 3;
      }
      if (score > 0) scored.add(MapEntry(chunk, score));
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    final top = scored.take(8).map((e) => e.key).toList();
    return top.isNotEmpty ? top : all.take(6).toList();
  }

  static String _buildContextBlock(List<ReferenceChunk> chunks) {
    final buf = StringBuffer();
    for (final c in chunks) {
      buf.writeln(
          "--- [Source: ${c.sourceFileName}, Sec./p.${c.pageOrSection}] ---");
      buf.writeln(c.content);
    }
    return buf.toString();
  }

  static Future<DoctorOrderSet> generateGroundedOrderFromDiagnosis({
    required String geminiApiKey,
    required String diagnosis,
    required List<ReferenceChunk> retrievedChunks,
  }) async {
    if (retrievedChunks.isEmpty || geminiApiKey.trim().isEmpty) {
      return _fallbackOrderSet(
        title: diagnosis,
        noteDetail: retrievedChunks.isEmpty
            ? 'No files in Reference Vault yet. Upload reference files in Ref Vault so AI can build orders from your sources.'
            : 'Enter your Gemini API Key to generate orders from your uploaded Reference Vault files.',
      );
    }

    const systemInstruction = """
You are ED-STAT's clinical order-set generator.
Use the PROVIDED REFERENCE CONTEXT from the user's Reference Vault as the primary clinical reference for medications, doses, monitoring, labs, and special orders.
For every order grounded in a source chunk, append [Source: <file>, p.<page>].
If a specific dose is not explicitly stated in the PROVIDED REFERENCE CONTEXT, mark it clearly as "Verify dose per [Source] / clinical reference".
Return ONLY valid JSON matching keys: title, category, is_emergency (bool), primary_survey (airway,breathing,circulation,disability,exposure), secondary_survey (symptoms,allergies,medications,past_history,last_meal,events), working_impression, admission (consent,service,disposition,diet,activity), nursing (o2_support,vitals,neuro_vs,io_monitoring), iv_fluids (list), labs_selected (list), stat_medications (list), maintenance_medications (list), special_orders (list), wof, referrals.
""";

    try {
      final response = await http.post(
        Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${geminiApiKey.trim()}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "system_instruction": {
            "parts": [{"text": systemInstruction}]
          },
          "generationConfig": {
            "temperature": 0.0,
            "responseMimeType": "application/json"
          },
          "contents": [
            {
              "parts": [
                {
                  "text":
                      "DIAGNOSIS: $diagnosis\n\nPROVIDED REFERENCE CONTEXT:\n${_buildContextBlock(retrievedChunks)}"
                }
              ]
            }
          ]
        }),
      );

      final decoded = jsonDecode(response.body);
      final rawJsonText =
          decoded['candidates'][0]['content']['parts'][0]['text'] as String;
      final parsed = Map<String, dynamic>.from(jsonDecode(rawJsonText));
      parsed['id'] = const Uuid().v4();
      parsed['updated_at'] = DateTime.now().toUtc().toIso8601String();
      return DoctorOrderSet.fromJson(parsed);
    } catch (_) {
      return _fallbackOrderSet(
        title: diagnosis,
        noteDetail:
            'Unable to reach Gemini or parse response. Review and edit manually before saving.',
      );
    }
  }

  /// Assesses uploaded/pasted Doctor's Note using Gemini + Reference Vault to cull out
  /// VS monitoring, Medication, Laboratory, and Special order, and prepares a copyable
  /// free-type draft alongside the editable DoctorOrderSet.
  static Future<DoctorsNoteExtractionResult>
      generateGroundedOrderFromDoctorsNote({
    required String geminiApiKey,
    required String doctorsNoteText,
    required List<ReferenceChunk> retrievedChunks,
  }) async {
    final cleanNote = doctorsNoteText.trim();
    if (cleanNote.isEmpty || geminiApiKey.trim().isEmpty) {
      final fallback = _fallbackOrderSet(
        title: "Order from Doctor's Note",
        noteDetail: cleanNote.isEmpty
            ? "Paste or upload Doctor's Note text."
            : cleanNote,
      );
      return DoctorsNoteExtractionResult(
        orderSet: fallback,
        culledFreeTypeDraft: cleanNote,
      );
    }

    const systemInstruction = """
You are ED-STAT's clinical note assessor.
Assess the physician's DOCTOR'S NOTE and cross-check against PROVIDED REFERENCE CONTEXT from the Reference Vault.
Cull out and organize:
1. VS / Monitoring (`nursing.vitals`, `nursing.o2_support`)
2. Medications (`stat_medications`, `maintenance_medications`)
3. Laboratory / Imaging (`labs_selected`)
4. Special Orders (`special_orders`)
Also provide a concise `culled_free_type_draft` string containing the extracted VS monitoring, medications, laboratory, and special orders so the doctor can edit them in the free-type field.
Append [Source: <file>, p.<page>] when a detail comes from PROVIDED REFERENCE CONTEXT.
Return ONLY valid JSON matching keys: title, category, is_emergency (bool), primary_survey (airway,breathing,circulation,disability,exposure), secondary_survey (symptoms,allergies,medications,past_history,last_meal,events), working_impression, admission (consent,service,disposition,diet,activity), nursing (o2_support,vitals,neuro_vs,io_monitoring), iv_fluids (list), labs_selected (list), stat_medications (list), maintenance_medications (list), special_orders (list), wof, referrals, culled_free_type_draft (string).
""";

    try {
      final response = await http.post(
        Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${geminiApiKey.trim()}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "system_instruction": {
            "parts": [{"text": systemInstruction}]
          },
          "generationConfig": {
            "temperature": 0.0,
            "responseMimeType": "application/json"
          },
          "contents": [
            {
              "parts": [
                {
                  "text":
                      "DOCTOR'S NOTE:\n$cleanNote\n\nPROVIDED REFERENCE CONTEXT:\n${_buildContextBlock(retrievedChunks)}"
                }
              ]
            }
          ]
        }),
      );

      final decoded = jsonDecode(response.body);
      final rawJsonText =
          decoded['candidates'][0]['content']['parts'][0]['text'] as String;
      final parsed = Map<String, dynamic>.from(jsonDecode(rawJsonText));
      parsed['id'] = const Uuid().v4();
      parsed['updated_at'] = DateTime.now().toUtc().toIso8601String();
      final orderSet = DoctorOrderSet.fromJson(parsed);

      final draftFromAi = (parsed['culled_free_type_draft'] as String?)?.trim();
      final builtDraft = (draftFromAi != null && draftFromAi.isNotEmpty)
          ? draftFromAi
          : [
              if ((orderSet.nursing['vitals'] ?? '').isNotEmpty)
                'VS Monitoring: ${orderSet.nursing['vitals']}',
              if (orderSet.statMedications.isNotEmpty)
                'STAT Meds: ${orderSet.statMedications.join("; ")}',
              if (orderSet.maintenanceMedications.isNotEmpty)
                'Maint Meds: ${orderSet.maintenanceMedications.join("; ")}',
              if (orderSet.labsSelected.isNotEmpty)
                'Labs: ${orderSet.labsSelected.join(", ")}',
              if (orderSet.specialOrders.isNotEmpty)
                'Special Orders: ${orderSet.specialOrders.join("; ")}',
            ].join('\n');

      return DoctorsNoteExtractionResult(
        orderSet: orderSet,
        culledFreeTypeDraft: builtDraft,
      );
    } catch (_) {
      return DoctorsNoteExtractionResult(
        orderSet: _fallbackOrderSet(
          title: "Order from Doctor's Note",
          noteDetail: cleanNote,
        ),
        culledFreeTypeDraft: cleanNote,
      );
    }
  }

  /// Uses Gemini + Reference Vault files to autofill medication dosing, route, stock, and notes.
  /// Returns both the drafted medication and a clear status/error message.
  static Future<Map<String, dynamic>> draftMedicationFromVaultWithStatus({
    required String geminiApiKey,
    required String genericOrQuery,
  }) async {
    final cleanKey = geminiApiKey.trim();
    if (cleanKey.isEmpty) {
      return {
        'medication': null,
        'message':
            'Gemini API key is missing. Enter your Gemini API key in AI Diagnosis Order or Doctor's Note first.',
      };
    }

    final allChunks = await LocalDbService.getReferenceChunks();
    if (allChunks.isEmpty) {
      return {
        'medication': null,
        'message':
            'No reference files found in Ref Vault. Upload a .pdf, .md, or .txt file in Ref Vault first.',
      };
    }

    final chunks = await searchRelevantChunks(genericOrQuery);

    const sys = """
You are ED-STAT's medication reference autofill assistant.
Look into the PROVIDED REFERENCE CONTEXT for the requested medication and extract accurate dosing details.
Prioritize generic_name; leave brand_name empty "" if not specified.
For route, use one of: "Syrup/Suspension", "IV Push/Infusion", "Tablet/Capsule", or "Vial".
Return ONLY valid JSON with keys: generic_name, brand_name, age_group ("Pediatric"|"Adult"|"Both"), route, dose_value (num), dose_unit ("mg/kg/day"|"mg/kg/dose"), frequency (string), divides_per_day (int), max_daily_mg (num), stock_mg (num), stock_ml (num), is_emergency (bool), contraindications (list of strings), notes (string with [Source: <file>, p.<page>]).
""";

    try {
      final res = await http.post(
        Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$cleanKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "system_instruction": {
            "parts": [{"text": sys}]
          },
          "generationConfig": {
            "temperature": 0.0,
            "responseMimeType": "application/json"
          },
          "contents": [
            {
              "parts": [
                {
                  "text":
                      "MEDICATION: $genericOrQuery\n\nPROVIDED REFERENCE CONTEXT:\n${_buildContextBlock(chunks)}"
                }
              ]
            }
          ]
        }),
      );

      if (res.statusCode != 200) {
        return {
          'medication': null,
          'message': 'Gemini API error (${res.statusCode}). Verify your Gemini API key.',
        };
      }

      final decoded = jsonDecode(res.body);
      final candidates = decoded['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) {
        return {
          'medication': null,
          'message': 'No response returned from Gemini for "$genericOrQuery".',
        };
      }

      final rawText =
          candidates[0]['content']['parts'][0]['text'] as String;
      final cleanedJson = rawText
          .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
          .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
          .replaceAll(RegExp(r'```$', multiLine: true), '')
          .trim();

      final map = Map<String, dynamic>.from(jsonDecode(cleanedJson));
      map['id'] = const Uuid().v4();
      map['updated_at'] = DateTime.now().toUtc().toIso8601String();
      if ((map['generic_name'] ?? '').toString().trim().isEmpty) {
        map['generic_name'] = genericOrQuery;
      }

      final med = CustomMedication.fromJson(map);
      return {
        'medication': med,
        'message': 'Auto-filled "${med.genericName}" from Reference Vault.',
      };
    } catch (e) {
      return {
        'medication': null,
        'message': 'Autofill error: $e',
      };
    }
  }

  static Future<CustomMedication?> draftMedicationFromVault({
    required String geminiApiKey,
    required String genericOrQuery,
  }) async {
    final result = await draftMedicationFromVaultWithStatus(
      geminiApiKey: geminiApiKey,
      genericOrQuery: genericOrQuery,
    );
    return result['medication'] as CustomMedication?;
  }

  /// Suggests weight-based or renal (eGFR / CKD / AKI) adjustments using Vault references + AI.
  static Future<String> suggestWeightAndRenalAdjustments({
    required DoctorOrderSet orderSet,
    required double? weightKg,
    required String ageSex,
    String? geminiApiKey,
  }) async {
    final combinedText = [
      orderSet.workingImpression,
      orderSet.secondarySurvey['symptoms'] ?? '',
      orderSet.secondarySurvey['past_history'] ?? '',
      orderSet.secondarySurvey['medications'] ?? '',
      ...orderSet.statMedications,
      ...orderSet.maintenanceMedications,
    ].join(' ');

    final lower = combinedText.toLowerCase();
    final hasRenalFlag = lower.contains('ckd') ||
        lower.contains('aki') ||
        lower.contains('kidney') ||
        lower.contains('renal') ||
        lower.contains('creatinine') ||
        lower.contains('egfr') ||
        lower.contains('dialysis');

    final chunks = await searchRelevantChunks(
        '$combinedText renal eGFR CKD AKI dose adjustment weight');

    final vaultCitations = chunks
        .map((c) => '[Source: ${c.sourceFileName}, p.${c.pageOrSection}]')
        .toSet()
        .join(', ');

    final suggestions = <String>[];
    if (weightKg == null || weightKg <= 0) {
      suggestions.add(
          'Weight missing: enter patient weight (kg) to verify weight-based doses and infusions.');
    } else {
      suggestions.add(
          'Weight-based check (${weightKg} kg): confirm mg/kg or mcg/kg/min doses and adult max daily caps.');
    }

    if (hasRenalFlag) {
      suggestions.add(
          'Renal / CKD / AKI flag detected in history or impression: calculate eGFR / creatinine clearance and verify renally cleared drugs against uploaded references${vaultCitations.isNotEmpty ? " ($vaultCitations)" : ""}.');
    }

    if (geminiApiKey != null &&
        geminiApiKey.trim().isNotEmpty &&
        chunks.isNotEmpty) {
      try {
        final prompt = """
Review the orders and history below strictly against the PROVIDED REFERENCE CONTEXT.
Provide concise bullet points (max 4 bullets) on weight-based dosing and eGFR / CKD / AKI adjustments, citing [Source: <file>, p.<page>] when supported by the context.

PATIENT WT: ${weightKg ?? 'unknown'} kg | AGE/SEX: $ageSex
IMPRESSION & SAMPLE: ${orderSet.workingImpression} | PMH: ${orderSet.secondarySurvey['past_history'] ?? ''} | Sx: ${orderSet.secondarySurvey['symptoms'] ?? ''}
ORDERS: ${[...orderSet.statMedications, ...orderSet.maintenanceMedications].join('; ')}

PROVIDED REFERENCE CONTEXT:
${_buildContextBlock(chunks)}
""";
        final res = await http.post(
          Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${geminiApiKey.trim()}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            "generationConfig": {"temperature": 0.0},
            "contents": [
              {
                "parts": [{"text": prompt}]
              }
            ]
          }),
        );
        final decoded = jsonDecode(res.body);
        final aiText =
            (decoded['candidates'][0]['content']['parts'][0]['text'] as String?)
                ?.trim();
        if (aiText != null && aiText.isNotEmpty) {
          suggestions.add('Reference & AI Adjustment Guidance:\n$aiText');
        }
      } catch (_) {}
    }

    return suggestions.join('\n• ');
  }

  static DoctorOrderSet _fallbackOrderSet({
    required String title,
    required String noteDetail,
  }) {
    return DoctorOrderSet(
      id: const Uuid().v4(),
      title: title,
      category: 'Emergency',
      isEmergency: true,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      primarySurvey: {
        'airway': 'Patent, self-maintained',
        'breathing': 'RR ___ cpm, SpO2 ___%',
        'circulation': 'HR ___ bpm, BP ___/___ mmHg',
        'disability':
            'GCS 15 (E4V5M6) | Pupils: 2-3mm EBRTL | RBS/CBG: ___ mg/dL',
        'exposure': 'No acute trauma noted',
      },
      secondarySurvey: {
        'symptoms': noteDetail,
        'allergies': 'NKDA',
        'medications': '',
        'past_history': '',
        'last_meal': '',
        'events': '',
      },
      workingImpression: title,
      admission: {
        'consent':
            'Patient seen and examined, please secure consent for admission and care.',
        'service':
            'Please admit under the service of Dr. ______________; inform AP once admitted.',
        'disposition': 'ER / Ward / ICU',
        'diet': 'NPO / Diet as tolerated',
        'activity': 'Bed rest with bathroom privileges',
      },
      nursing: {
        'o2_support': 'Hook to O2 support to maintain SpO2 >= 94%',
        'vitals': 'Q1 hr',
        'neuro_vs': 'Q1 hr',
        'io_monitoring': 'Qshift',
      },
      ivFluids: ['Line 1: PNSS 1L to run at ___ cc/hr'],
      labsSelected: [
        'CBC, PLATELET COUNT',
        '12 ECG',
        'S. CREATININE',
        'S. ELECTROLYTES (NA, K, CL)'
      ],
      statMedications: [],
      maintenanceMedications: [],
      specialOrders: [
        'Please inform Attending Physician once received at room and relay all results.'
      ],
      wof: 'Notify MD for hypotension, desaturation, or clinical deterioration.',
      referrals: 'Refer to specialty service as indicated.',
    );
  }
}

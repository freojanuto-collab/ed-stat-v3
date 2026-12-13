import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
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

  static Future<void> ingestRawTextNote({
    required String title,
    required String rawText,
  }) async {
    final clean = rawText.trim();
    if (clean.isEmpty) return;
    final cleanTitle =
        title.trim().isEmpty ? 'Pasted_Reference_Note.txt' : title.trim();
    final sections = clean.split(RegExp(r'\n(?=##+ )'));
    final chunks = <ReferenceChunk>[];
    const uuid = Uuid();
    for (int i = 0; i < sections.length; i++) {
      final sec = sections[i].trim();
      if (sec.isNotEmpty) {
        chunks.add(ReferenceChunk(
          id: uuid.v4(),
          sourceFileName: cleanTitle,
          pageOrSection: i + 1,
          content: sec,
        ));
      }
    }
    if (chunks.isEmpty) {
      chunks.add(ReferenceChunk(
        id: uuid.v4(),
        sourceFileName: cleanTitle,
        pageOrSection: 1,
        content: clean,
      ));
    }
    await LocalDbService.addReferenceChunks(chunks);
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

  static List<String> _extractMatchingLines(
    List<ReferenceChunk> chunks,
    List<String> filterTerms,
  ) {
    final matches = <String>[];
    for (final c in chunks) {
      final lines = c.content.split(RegExp(r'[\r\n]+'));
      for (final rawLine in lines) {
        final line = rawLine.trim();
        if (line.length < 4) continue;
        final lower = line.toLowerCase();
        if (filterTerms.any((t) => lower.contains(t))) {
          final tagged = '$line [Source: ${c.sourceFileName}, p.${c.pageOrSection}]';
          if (!matches.contains(tagged)) {
            matches.add(tagged);
          }
        }
      }
    }
    return matches.take(8).toList();
  }

  /// 100% Offline / No-API-Key Diagnosis Order Builder using uploaded Reference Vault chunks
  /// and matching standing order sets.
  static Future<DoctorOrderSet> generateGroundedOrderFromDiagnosis({
    String? geminiApiKey,
    required String diagnosis,
    required List<ReferenceChunk> retrievedChunks,
  }) async {
    final existingSets = await LocalDbService.getOrderSets();
    final lowerDiag = diagnosis.toLowerCase();

    DoctorOrderSet? matchedTemplate;
    for (final s in existingSets) {
      final t = s.title.toLowerCase();
      final imp = s.workingImpression.toLowerCase();
      if (t.contains(lowerDiag) ||
          imp.contains(lowerDiag) ||
          lowerDiag.split(RegExp(r'\W+')).any((w) => w.length > 3 && (t.contains(w) || imp.contains(w)))) {
        matchedTemplate = s;
        break;
      }
    }

    final base = matchedTemplate?.copyWith(
          id: const Uuid().v4(),
          title: diagnosis,
          workingImpression: diagnosis,
        ) ??
        _fallbackOrderSet(
          title: diagnosis,
          noteDetail: retrievedChunks.isEmpty
              ? 'Built from local standing template. Upload files in Ref Vault to pull custom protocol lines without needing an API key.'
              : 'Matched from ${retrievedChunks.length} Reference Vault section(s).',
        );

    if (retrievedChunks.isEmpty) return base;

    final vaultMeds = _extractMatchingLines(retrievedChunks, [
      'mg',
      'mcg',
      'iv',
      'po',
      'tab',
      'cap',
      'syrup',
      'drip',
      'infusion',
      'bolus',
      'q4h',
      'q6h',
      'q8h',
      'q12h',
      'q24h',
      'stat',
    ]);

    final vaultLabs = _extractMatchingLines(retrievedChunks, [
      'cbc',
      'ecg',
      'ekg',
      'creatinine',
      'electrolyte',
      'abg',
      'vbg',
      'troponin',
      'urinalysis',
      'xray',
      'x-ray',
      'ct',
      'ultrasound',
      'utz',
      'culture',
      'procalcitonin',
    ]);

    final vaultSpecial = _extractMatchingLines(retrievedChunks, [
      'monitor',
      'vitals',
      'o2',
      'oxygen',
      'npo',
      'diet',
      'refer',
      'watch',
      'warning',
      'target',
      'repeat',
    ]);

    return base.copyWith(
      statMedications: [
        if (vaultMeds.isNotEmpty) ...vaultMeds.take(4),
        ...base.statMedications,
      ],
      labsSelected: [
        if (vaultLabs.isNotEmpty) ...vaultLabs.take(4),
        ...base.labsSelected,
      ],
      specialOrders: [
        if (vaultSpecial.isNotEmpty) ...vaultSpecial.take(3),
        ...base.specialOrders,
      ],
    );
  }

  /// 100% Offline / No-API-Key Doctor's Note culler: extracts VS monitoring, Medications,
  /// Laboratory, and Special Orders from the Doctor's Note and Reference Vault chunks.
  static Future<DoctorsNoteExtractionResult>
      generateGroundedOrderFromDoctorsNote({
    String? geminiApiKey,
    required String doctorsNoteText,
    required List<ReferenceChunk> retrievedChunks,
  }) async {
    final cleanNote = doctorsNoteText.trim();
    final rawLines = cleanNote
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final vsLines = <String>[];
    final medLines = <String>[];
    final labLines = <String>[];
    final specialLines = <String>[];

    for (final line in rawLines) {
      final low = line.toLowerCase();
      if (low.contains('bp') ||
          low.contains('hr') ||
          low.contains('rr') ||
          low.contains('spo2') ||
          low.contains('temp') ||
          low.contains('t:') ||
          low.contains('vitals') ||
          low.contains('monitor') ||
          low.contains('o2') ||
          low.contains('i&o')) {
        vsLines.add(line);
      } else if (low.contains('mg') ||
          low.contains('mcg') ||
          low.contains('iv') ||
          low.contains('po') ||
          low.contains('tab') ||
          low.contains('cap') ||
          low.contains('syrup') ||
          low.contains('q6h') ||
          low.contains('q8h') ||
          low.contains('q12h') ||
          low.contains('q24h') ||
          low.contains('stat')) {
        medLines.add(line);
      } else if (low.contains('cbc') ||
          low.contains('ecg') ||
          low.contains('creatinine') ||
          low.contains('electrolyte') ||
          low.contains('abg') ||
          low.contains('vbg') ||
          low.contains('lab') ||
          low.contains('xray') ||
          low.contains('x-ray') ||
          low.contains('ct') ||
          low.contains('utz') ||
          low.contains('urinalysis')) {
        labLines.add(line);
      } else {
        specialLines.add(line);
      }
    }

    if (retrievedChunks.isNotEmpty) {
      medLines.addAll(_extractMatchingLines(retrievedChunks, [
        'mg',
        'mcg',
        'iv',
        'po',
        'q8h',
        'q12h',
        'q24h',
      ]).take(3));
    }

    final fallback = _fallbackOrderSet(
      title: "Order from Doctor's Note",
      noteDetail: cleanNote.isEmpty ? "Paste or upload Doctor's Note text." : cleanNote,
    ).copyWith(
      nursing: {
        'o2_support': 'Hook to O2 support to maintain SpO2 >= 94%',
        'vitals': vsLines.isNotEmpty ? vsLines.join('; ') : 'Q1 hr',
        'neuro_vs': 'Q1 hr',
        'io_monitoring': 'Qshift',
      },
      statMedications: medLines,
      labsSelected: labLines.isNotEmpty
          ? labLines
          : ['CBC, PLATELET COUNT', '12 ECG', 'S. CREATININE'],
      specialOrders: [
        ...specialLines,
        'Please inform Attending Physician once received at room and relay all results.',
      ],
    );

    final draftLines = <String>[
      if (vsLines.isNotEmpty) 'VS Monitoring: ${vsLines.join("; ")}',
      if (medLines.isNotEmpty) 'Medications: ${medLines.join("; ")}',
      if (labLines.isNotEmpty) 'Laboratory: ${labLines.join(", ")}',
      if (specialLines.isNotEmpty) 'Special Orders: ${specialLines.join("; ")}',
    ];

    return DoctorsNoteExtractionResult(
      orderSet: fallback,
      culledFreeTypeDraft: draftLines.isNotEmpty ? draftLines.join('\n') : cleanNote,
    );
  }

  /// 100% Offline / No-API-Key Medication Autofill:
  /// Searches your existing Medication Bank first, then scans uploaded Reference Vault
  /// documents for matching generic names, doses, routes, and frequencies.
  static Future<Map<String, dynamic>> draftMedicationFromVaultWithStatus({
    String? geminiApiKey,
    required String genericOrQuery,
  }) async {
    final query = genericOrQuery.trim();
    if (query.isEmpty) {
      return {
        'medication': null,
        'message': 'Enter a generic medication name first (e.g., Omeprazole, Ceftriaxone).',
      };
    }

    final lowerQ = query.toLowerCase();
    final bankMeds = await LocalDbService.getMedications();

    // 1. Check built-in / saved Medication Bank first
    for (final m in bankMeds) {
      if (m.genericName.toLowerCase().contains(lowerQ) ||
          m.brandName.toLowerCase().contains(lowerQ) ||
          lowerQ.contains(m.genericName.toLowerCase())) {
        return {
          'medication': m.copyWithId(const Uuid().v4()),
          'message':
              'Autofilled "${m.genericName}" from Medication Bank (${m.doseValue} ${m.doseUnit}, ${m.frequency}).',
        };
      }
    }

    // 2. Scan uploaded Reference Vault chunks locally (no API key needed)
    final chunks = await searchRelevantChunks(query);
    if (chunks.isEmpty) {
      return {
        'medication': null,
        'message':
            'No match for "$query" in Medication Bank and no Reference Vault files uploaded yet. Add files in Ref Vault or enter dose manually.',
      };
    }

    String matchedSnippet = '';
    String matchedSource = '';
    for (final c in chunks) {
      for (final rawLine in c.content.split(RegExp(r'[\r\n]+'))) {
        final line = rawLine.trim();
        if (line.toLowerCase().contains(lowerQ)) {
          matchedSnippet = line;
          matchedSource = '[Source: ${c.sourceFileName}, p.${c.pageOrSection}]';
          break;
        }
      }
      if (matchedSnippet.isNotEmpty) break;
    }

    if (matchedSnippet.isEmpty) {
      final firstChunk = chunks.first;
      matchedSnippet = firstChunk.content.length > 180
          ? firstChunk.content.substring(0, 180)
          : firstChunk.content;
      matchedSource =
          '[Source: ${firstChunk.sourceFileName}, p.${firstChunk.pageOrSection}]';
    }

    final doseMatch =
        RegExp(r'(\d+(?:\.\d+)?)\s*(mg/kg/day|mg/kg/dose|mg|g|mcg)',
                caseSensitive: false)
            .firstMatch(matchedSnippet);
    final extractedDose =
        double.tryParse(doseMatch?.group(1) ?? '') ?? 10.0;
    final extractedUnitRaw = (doseMatch?.group(2) ?? 'mg/kg/day').toLowerCase();
    final doseUnit =
        extractedUnitRaw == 'mg/kg/dose' ? 'mg/kg/dose' : 'mg/kg/day';

    final lowerSnippet = matchedSnippet.toLowerCase();
    String detectedRoute = 'Tablet/Capsule';
    if (lowerSnippet.contains('syrup') || lowerSnippet.contains('suspension')) {
      detectedRoute = 'Syrup/Suspension';
    } else if (lowerSnippet.contains('vial')) {
      detectedRoute = 'Vial';
    } else if (lowerSnippet.contains('iv') || lowerSnippet.contains('infusion')) {
      detectedRoute = 'IV Push/Infusion';
    }

    String detectedFreq = 'TID (q8h)';
    if (lowerSnippet.contains('q24h') || lowerSnippet.contains('od')) {
      detectedFreq = 'OD (q24h)';
    } else if (lowerSnippet.contains('q12h') || lowerSnippet.contains('bid')) {
      detectedFreq = 'BID (q12h)';
    } else if (lowerSnippet.contains('q6h') || lowerSnippet.contains('qid')) {
      detectedFreq = 'QID (q6h)';
    }

    final drafted = CustomMedication(
      id: const Uuid().v4(),
      genericName: query,
      brandName: '',
      ageGroup: 'Both',
      route: detectedRoute,
      doseValue: extractedDose,
      doseUnit: doseUnit,
      frequency: detectedFreq,
      dividesPerDay: detectedFreq.contains('q24h')
          ? 1
          : (detectedFreq.contains('q12h') ? 2 : 3),
      maxDailyMg: 4000.0,
      stockMg: 250.0,
      stockMl: detectedRoute == 'Syrup/Suspension' ? 5.0 : 1.0,
      diluent: detectedRoute == 'Syrup/Suspension' ? 'PO' : 'PNSS/D5W',
      isEmergency: false,
      contraindications: const [],
      notes: '$matchedSnippet $matchedSource'.trim(),
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );

    return {
      'medication': drafted,
      'message': 'Autofilled "$query" from Reference Vault $matchedSource (no API key required).',
    };
  }

  static Future<CustomMedication?> draftMedicationFromVault({
    String? geminiApiKey,
    required String genericOrQuery,
  }) async {
    final result = await draftMedicationFromVaultWithStatus(
      geminiApiKey: geminiApiKey,
      genericOrQuery: genericOrQuery,
    );
    return result['medication'] as CustomMedication?;
  }

  /// Offline weight & renal check using Reference Vault chunks (no API key required).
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
          'Renal / CKD / AKI flag detected: calculate eGFR / creatinine clearance and verify renally cleared drugs against uploaded references${vaultCitations.isNotEmpty ? " ($vaultCitations)" : ""}.');
    }

    final vaultHints = _extractMatchingLines(chunks, ['egfr', 'ckd', 'aki', 'renal', 'dose']);
    if (vaultHints.isNotEmpty) {
      suggestions.add('Vault Notes:
• ${vaultHints.take(3).join("\n• ")}');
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

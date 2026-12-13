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
        final txt = _sanitizeText(extractedPages[i]);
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
              'PDF "$fileName" uses compressed or scanned pages. Paste protocol text or dosing notes via Paste Notes for text matching.',
        ));
      }
    } else {
      final rawText = _sanitizeText(await file.readAsString());
      final sections = rawText.split(RegExp(r'\n(?=##+ )'));
      for (int i = 0; i < sections.length; i++) {
        final sec = _sanitizeText(sections[i]);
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
    final clean = _sanitizeText(rawText);
    if (clean.isEmpty) return;
    final cleanTitle =
        title.trim().isEmpty ? 'Pasted_Reference_Note.txt' : title.trim();
    final sections = clean.split(RegExp(r'\n(?=##+ )'));
    final chunks = <ReferenceChunk>[];
    const uuid = Uuid();
    for (int i = 0; i < sections.length; i++) {
      final sec = _sanitizeText(sections[i]);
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

  /// Strips binary/garbled characters, PDF dictionary syntax, and XML metadata tags
  /// so only human-readable clinical text lines ever enter orders or autofill.
  static String _sanitizeText(String input) {
    if (input.isEmpty) return '';
    // Keep standard printable ASCII + common punctuation + newlines
    final cleanedChars = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 10 || rune == 13 || (rune >= 32 && rune <= 126)) {
        cleanedChars.writeCharCode(rune);
      } else if (rune == 8226 || rune == 176) {
        // Bullet '•' or degree '°'
        cleanedChars.writeCharCode(rune);
      } else {
        cleanedChars.write(' ');
      }
    }

    var text = cleanedChars.toString();
    // Remove PDF syntax tokens & XML tags
    text = text.replaceAll(RegExp(r'<<[^>]*>>'), ' ');
    text = text.replaceAll(RegExp(r'<[^>]+>'), ' ');
    text = text.replaceAll(
      RegExp(
        r'/(?:Filter|FlateDecode|DecodeParms|Columns|Predictor|Type|Length|Prev|Root|Size|Index|Info|OpenAction|Subtype|Font|BaseFont|Encoding|Resources|XObject|ProcSet|MediaBox|CropBox|Annots|Contents|Parent|Kids|Count)\b[^\s]*',
        caseSensitive: false,
      ),
      ' ',
    );
    text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
    text = text.replaceAll(RegExp(r'\n\s*\n+'), '\n');
    return text.trim();
  }

  static bool _isCleanReadableLine(String line) {
    final s = line.trim();
    if (s.length < 4 || s.length > 160) return false;
    final lower = s.toLowerCase();
    if (lower.contains('flatedecode') ||
        lower.contains('decodeparms') ||
        lower.contains('openaction') ||
        lower.contains('endobj') ||
        lower.contains('endstream') ||
        lower.contains('xref') ||
        lower.contains('trailer') ||
        lower.contains('dc:subject') ||
        lower.contains('pdf document') ||
        lower.contains('uses compressed')) {
      return false;
    }
    // Count alphanumeric vs symbol/punctuation characters
    int alphaNum = 0;
    int weirdSymbols = 0;
    for (final rune in s.runes) {
      final isLetter = (rune >= 65 && rune <= 90) || (rune >= 97 && rune <= 122);
      final isDigit = rune >= 48 && rune <= 57;
      if (isLetter || isDigit) {
        alphaNum++;
      } else if (rune == 32 ||
          rune == 46 ||
          rune == 44 ||
          rune == 45 ||
          rune == 47 ||
          rune == 58 ||
          rune == 40 ||
          rune == 41 ||
          rune == 37 ||
          rune == 43 ||
          rune == 61 ||
          rune == 60 ||
          rune == 62) {
        // normal clinical punctuation
      } else {
        weirdSymbols++;
      }
    }
    if (alphaNum < 4) return false;
    if (weirdSymbols > 3) return false;
    // Reject long runs of random mixed-case punctuation/symbols without spaces
    final words = s.split(RegExp(r'\s+'));
    final readableWords = words
        .where((w) => RegExp(r'^[A-Za-z0-9\-\./%()]{2,}$').hasMatch(w))
        .length;
    return readableWords >= 2;
  }

  static String extractTextFromBytes(Uint8List bytes, String fileName) {
    if (fileName.toLowerCase().endsWith('.pdf')) {
      final pages = _extractTextFromPdfBytes(bytes);
      if (pages.isNotEmpty) return _sanitizeText(pages.join('\n\n'));
      return '';
    }
    return _sanitizeText(utf8.decode(bytes, allowMalformed: true));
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
        final cleanTok = _sanitizeText(token);
        if (_isCleanReadableLine(cleanTok)) {
          buffer.writeln(cleanTok);
        }
      }
    }

    final fullText = _sanitizeText(buffer.toString());
    if (fullText.isEmpty) return [];

    final cleanLines = fullText
        .split('\n')
        .map((l) => l.trim())
        .where(_isCleanReadableLine)
        .toList();
    if (cleanLines.isEmpty) return [];

    final joined = cleanLines.join('\n');
    final pages = <String>[];
    for (int i = 0; i < joined.length; i += 1800) {
      final end = (i + 1800 < joined.length) ? i + 1800 : joined.length;
      pages.add(joined.substring(i, end));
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
      final cleanContent = _sanitizeText(chunk.content);
      if (!_isCleanReadableLine(cleanContent) &&
          !cleanContent.toLowerCase().contains('mg') &&
          !cleanContent.toLowerCase().contains('dose')) {
        continue;
      }
      final lower = cleanContent.toLowerCase();
      int score = 0;
      for (final kw in keywords) {
        if (lower.contains(kw)) score += 3;
      }
      if (score > 0) {
        scored.add(MapEntry(
          ReferenceChunk(
            id: chunk.id,
            sourceFileName: chunk.sourceFileName,
            pageOrSection: chunk.pageOrSection,
            content: cleanContent,
          ),
          score,
        ));
      }
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.take(8).map((e) => e.key).toList();
  }

  static List<String> _extractMatchingLines(
    List<ReferenceChunk> chunks,
    List<String> filterTerms,
  ) {
    final matches = <String>[];
    for (final c in chunks) {
      final cleanChunk = _sanitizeText(c.content);
      final lines = cleanChunk.split(RegExp(r'[\r\n]+'));
      for (final rawLine in lines) {
        final line = rawLine.trim();
        if (!_isCleanReadableLine(line)) continue;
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
          lowerDiag.split(RegExp(r'\W+')).any(
              (w) => w.length > 3 && (t.contains(w) || imp.contains(w)))) {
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
              ? 'Built from local standing template. Paste protocol notes in Ref Vault or enter custom lines directly.'
              : 'Matched from ${retrievedChunks.length} Reference Vault section(s).',
        );

    if (retrievedChunks.isEmpty) return base;

    final vaultMeds = _extractMatchingLines(retrievedChunks, [
      'mg/kg',
      'mcg/kg',
      'mg iv',
      'mg po',
      'tab po',
      'cap po',
      'syrup',
      'infusion',
      'bolus',
      'q4h',
      'q6h',
      'q8h',
      'q12h',
      'q24h',
    ]);

    final vaultLabs = _extractMatchingLines(retrievedChunks, [
      'cbc',
      '12 ecg',
      'creatinine',
      'electrolyte',
      'troponin',
      'urinalysis',
      'ultrasound',
      'procalcitonin',
    ]);

    final vaultSpecial = _extractMatchingLines(retrievedChunks, [
      'vitals',
      'oxygen',
      'diet',
      'refer',
      'target',
      'repeat',
    ]);

    return base.copyWith(
      statMedications: <String>[
        ...vaultMeds.take(4),
        ...base.statMedications,
      ],
      labsSelected: <String>[
        ...vaultLabs.take(4),
        ...base.labsSelected,
      ],
      specialOrders: <String>[
        ...vaultSpecial.take(3),
        ...base.specialOrders,
      ],
    );
  }

  static Future<DoctorsNoteExtractionResult>
      generateGroundedOrderFromDoctorsNote({
    String? geminiApiKey,
    required String doctorsNoteText,
    required List<ReferenceChunk> retrievedChunks,
  }) async {
    final cleanNote = _sanitizeText(doctorsNoteText);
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
        'mg/kg',
        'mcg/kg',
        'q8h',
        'q12h',
        'q24h',
      ]).take(3));
    }

    final fallback = _fallbackOrderSet(
      title: "Order from Doctor's Note",
      noteDetail:
          cleanNote.isEmpty ? "Paste or upload Doctor's Note text." : cleanNote,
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
      culledFreeTypeDraft:
          draftLines.isNotEmpty ? draftLines.join('\n') : cleanNote,
    );
  }

  static Future<Map<String, dynamic>> draftMedicationFromVaultWithStatus({
    String? geminiApiKey,
    required String genericOrQuery,
  }) async {
    final query = _sanitizeText(genericOrQuery);
    if (query.isEmpty) {
      return {
        'medication': null,
        'message':
            'Enter a generic medication name first (e.g., Omeprazole, Ceftriaxone).',
      };
    }

    final lowerQ = query.toLowerCase();
    final bankMeds = await LocalDbService.getMedications();

    for (final m in bankMeds) {
      if (m.genericName.toLowerCase().contains(lowerQ) ||
          m.brandName.toLowerCase().contains(lowerQ) ||
          lowerQ.contains(m.genericName.toLowerCase())) {
        return {
          'medication': CustomMedication(
            id: const Uuid().v4(),
            genericName: m.genericName,
            brandName: m.brandName,
            ageGroup: m.ageGroup,
            route: m.route,
            doseValue: m.doseValue,
            doseUnit: m.doseUnit,
            frequency: m.frequency,
            dividesPerDay: m.dividesPerDay,
            maxDailyMg: m.maxDailyMg,
            stockMg: m.stockMg,
            stockMl: m.stockMl,
            diluent: m.diluent,
            isEmergency: m.isEmergency,
            contraindications: m.contraindications,
            notes: m.notes,
            updatedAt: DateTime.now().toUtc().toIso8601String(),
          ),
          'message':
              'Autofilled "${m.genericName}" from Medication Bank (${m.doseValue} ${m.doseUnit}, ${m.frequency}).',
        };
      }
    }

    final chunks = await searchRelevantChunks(query);
    if (chunks.isEmpty) {
      return {
        'medication': null,
        'message':
            'No readable dosing match for "$query" in Medication Bank or Reference Vault. Use Paste Notes in Ref Vault or enter dose manually.',
      };
    }

    String matchedSnippet = '';
    String matchedSource = '';
    for (final c in chunks) {
      for (final rawLine in _sanitizeText(c.content).split(RegExp(r'[\r\n]+'))) {
        final line = rawLine.trim();
        if (!_isCleanReadableLine(line)) continue;
        if (line.toLowerCase().contains(lowerQ)) {
          matchedSnippet = line;
          matchedSource = '[Source: ${c.sourceFileName}, p.${c.pageOrSection}]';
          break;
        }
      }
      if (matchedSnippet.isNotEmpty) break;
    }

    if (matchedSnippet.isEmpty) {
      return {
        'medication': null,
        'message':
            'No clear readable dosing line for "$query" in indexed vault text. Paste clean text notes in Ref Vault or enter dose manually.',
      };
    }

    final doseMatch = RegExp(
            r'(\d+(?:\.\d+)?)\s*(mg/kg/day|mg/kg/dose|mg|g|mcg)',
            caseSensitive: false)
        .firstMatch(matchedSnippet);
    final extractedDose = double.tryParse(doseMatch?.group(1) ?? '') ?? 10.0;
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
      'message':
          'Autofilled "$query" from Reference Vault $matchedSource.',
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

    final vaultHints =
        _extractMatchingLines(chunks, ['egfr', 'ckd', 'aki', 'renal', 'dose']);
    if (vaultHints.isNotEmpty) {
      suggestions.add('Vault Notes:\n• ${vaultHints.take(3).join("\n• ")}');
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

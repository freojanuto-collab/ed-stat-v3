import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/order_set_model.dart';
import '../models/saved_patient_order_model.dart';
import '../models/medication_model.dart';
import '../models/reference_chunk_model.dart';
import 'google_drive_sync_service.dart';

class LocalDbService {
  static const String _orderSetsKey = 'edstat_order_sets_v5';
  static const String _patientOrdersKey = 'edstat_saved_patient_orders_v5';
  static const String _medsKey = 'edstat_medications_v5';
  static const String _refsKey = 'edstat_reference_chunks_v5';
  static const String _autofillMedsKey = 'edstat_remembered_med_lines_v1';

  static const String _docNameKey = 'edstat_doctor_name';
  static const String _docLicenseKey = 'edstat_doctor_license';
  static const String _attendingEmKey = 'edstat_attending_em';

  static Future<Map<String, String>> getPhysicianProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'doctor_name': prefs.getString(_docNameKey) ?? 'FREOMEL RYAN E. JANUTO, MD',
      'license_no': prefs.getString(_docLicenseKey) ?? '145966',
      'attending_em': prefs.getString(_attendingEmKey) ?? '',
    };
  }

  static Future<void> savePhysicianProfile({
    required String doctorName,
    required String licenseNo,
    required String attendingEm,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_docNameKey, doctorName);
    await prefs.setString(_docLicenseKey, licenseNo);
    await prefs.setString(_attendingEmKey, attendingEm);
    GoogleDriveSyncService.instance.pushToDriveNow();
  }

  // Remembered encoded medication order lines for autofill
  static Future<List<String>> getRememberedMedications() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_autofillMedsKey) ?? [];
  }

  static Future<void> rememberMedicationLine(String orderLine) async {
    final clean = orderLine.trim();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(_autofillMedsKey) ?? [];
    existing.removeWhere((e) => e.toLowerCase() == clean.toLowerCase());
    existing.insert(0, clean);
    if (existing.length > 40) {
      existing.removeRange(40, existing.length);
    }
    await prefs.setStringList(_autofillMedsKey, existing);
  }

  // Saved Per-Patient Orders (Chart Registry)
  static Future<List<SavedPatientOrder>> getSavedPatientOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_patientOrdersKey);
    if (raw == null) return [];
    final List decoded = jsonDecode(raw);
    return decoded.map((e) => SavedPatientOrder.fromJson(e)).toList();
  }

  static Future<void> savePatientOrder(SavedPatientOrder patientOrder) async {
    final list = await getSavedPatientOrders();
    final idx = list.indexWhere((e) => e.id == patientOrder.id);
    if (idx >= 0) {
      list[idx] = patientOrder;
    } else {
      list.insert(0, patientOrder);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _patientOrdersKey, jsonEncode(list.map((e) => e.toJson()).toList()));
    await GoogleDriveSyncService.instance.pushToDriveNow();
  }

  static Future<void> deletePatientOrder(String id) async {
    final list = await getSavedPatientOrders();
    list.removeWhere((e) => e.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _patientOrdersKey, jsonEncode(list.map((e) => e.toJson()).toList()));
    await GoogleDriveSyncService.instance.pushToDriveNow();
  }

  // Standing Diagnosis Order Sets
  static Future<List<DoctorOrderSet>> getOrderSets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_orderSetsKey);
    if (raw == null) {
      final seedStr =
          await rootBundle.loadString('assets/seed/default_order_sets.json');
      final List decodedSeed = jsonDecode(seedStr);
      final sets = decodedSeed.map((e) => DoctorOrderSet.fromJson(e)).toList();
      await saveOrderSets(sets, syncCloud: false);
      return sets;
    }
    final List decoded = jsonDecode(raw);
    return decoded.map((e) => DoctorOrderSet.fromJson(e)).toList();
  }

  static Future<void> saveOrderSets(List<DoctorOrderSet> list,
      {bool syncCloud = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _orderSetsKey, jsonEncode(list.map((e) => e.toJson()).toList()));
    if (syncCloud) {
      await GoogleDriveSyncService.instance.pushToDriveNow();
    }
  }

  static Future<void> deleteOrderSet(String id) async {
    final list = await getOrderSets();
    list.removeWhere((e) => e.id == id);
    await saveOrderSets(list, syncCloud: true);
  }

  static Future<void> upsertOrderSet(DoctorOrderSet item) async {
    final list = await getOrderSets();
    final idx = list.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.insert(0, item);
    }
    await saveOrderSets(list, syncCloud: true);
  }

  // Predetermined & Custom Medications (Create, Edit, Delete)
  static Future<List<CustomMedication>> getMedications() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_medsKey);
    if (raw == null) {
      final seedStr =
          await rootBundle.loadString('assets/seed/default_medications.json');
      final List decodedSeed = jsonDecode(seedStr);
      final meds =
          decodedSeed.map((e) => CustomMedication.fromJson(e)).toList();
      await saveMedications(meds, syncCloud: false);
      return meds;
    }
    final List decoded = jsonDecode(raw);
    return decoded.map((e) => CustomMedication.fromJson(e)).toList();
  }

  static Future<void> saveMedications(List<CustomMedication> list,
      {bool syncCloud = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _medsKey, jsonEncode(list.map((e) => e.toJson()).toList()));
    if (syncCloud) {
      await GoogleDriveSyncService.instance.pushToDriveNow();
    }
  }

  static Future<void> upsertMedication(CustomMedication med) async {
    final list = await getMedications();
    final idx = list.indexWhere((e) => e.id == med.id);
    if (idx >= 0) {
      list[idx] = med;
    } else {
      list.insert(0, med);
    }
    await saveMedications(list, syncCloud: true);
  }

  static Future<void> addMedication(CustomMedication med) => upsertMedication(med);

  static Future<void> deleteMedication(String id) async {
    final list = await getMedications();
    list.removeWhere((e) => e.id == id);
    await saveMedications(list, syncCloud: true);
  }

  // Reference Vault Chunks
  static Future<List<ReferenceChunk>> getReferenceChunks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_refsKey);
    if (raw == null) return [];
    final List decoded = jsonDecode(raw);
    return decoded.map((e) => ReferenceChunk.fromJson(e)).toList();
  }

  static Future<void> addReferenceChunks(List<ReferenceChunk> newChunks) async {
    final existing = await getReferenceChunks();
    existing.addAll(newChunks);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _refsKey, jsonEncode(existing.map((e) => e.toJson()).toList()));
    await GoogleDriveSyncService.instance.pushToDriveNow();
  }

  static Future<void> clearReferenceFile(String fileName) async {
    final existing = await getReferenceChunks();
    existing.removeWhere((e) => e.sourceFileName == fileName);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _refsKey, jsonEncode(existing.map((e) => e.toJson()).toList()));
    await GoogleDriveSyncService.instance.pushToDriveNow();
  }

  static Future<String> exportFullBackupJson() async {
    final sets = await getOrderSets();
    final patients = await getSavedPatientOrders();
    final meds = await getMedications();
    final refs = await getReferenceChunks();
    final prof = await getPhysicianProfile();
    final remembered = await getRememberedMedications();
    return jsonEncode({
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'physician_profile': prof,
      'remembered_medications': remembered,
      'patient_orders': patients.map((e) => e.toJson()).toList(),
      'order_sets': sets.map((e) => e.toJson()).toList(),
      'medications': meds.map((e) => e.toJson()).toList(),
      'references': refs.map((e) => e.toJson()).toList(),
    });
  }

  static Future<void> importFullBackupJson(String rawJson) async {
    final Map<String, dynamic> data = jsonDecode(rawJson);
    final prefs = await SharedPreferences.getInstance();

    if (data['physician_profile'] is Map) {
      final prof = Map<String, dynamic>.from(data['physician_profile']);
      await prefs.setString(
          _docNameKey, prof['doctor_name'] ?? 'FREOMEL RYAN E. JANUTO, MD');
      await prefs.setString(_docLicenseKey, prof['license_no'] ?? '145966');
      await prefs.setString(_attendingEmKey, prof['attending_em'] ?? '');
    }
    if (data['remembered_medications'] is List) {
      await prefs.setStringList(_autofillMedsKey,
          List<String>.from(data['remembered_medications']));
    }
    if (data['patient_orders'] is List) {
      await prefs.setString(
          _patientOrdersKey, jsonEncode(data['patient_orders']));
    }
    if (data['order_sets'] is List) {
      await prefs.setString(_orderSetsKey, jsonEncode(data['order_sets']));
    }
    if (data['medications'] is List) {
      await prefs.setString(_medsKey, jsonEncode(data['medications']));
    }
    if (data['references'] is List) {
      await prefs.setString(_refsKey, jsonEncode(data['references']));
    }
  }
}

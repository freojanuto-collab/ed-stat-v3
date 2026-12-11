import 'order_set_model.dart';

class SavedPatientOrder {
  final String id;
  final String facilityTitle;
  final String patientName;
  final String ageSex;
  final String room;
  final double? weightKg;
  final String dateTimeStr;
  final String doctorName;
  final String licenseNo;
  final String attendingEmPhysician;
  final DoctorOrderSet orderSet;
  final String savedAtIso;

  SavedPatientOrder({
    required this.id,
    required this.facilityTitle,
    required this.patientName,
    required this.ageSex,
    required this.room,
    required this.weightKg,
    required this.dateTimeStr,
    required this.doctorName,
    required this.licenseNo,
    required this.attendingEmPhysician,
    required this.orderSet,
    required this.savedAtIso,
  });

  factory SavedPatientOrder.fromJson(Map<String, dynamic> json) {
    return SavedPatientOrder(
      id: json['id'] ?? '',
      facilityTitle: json['facility_title'] ?? "DOCTOR'S ORDER",
      patientName: json['patient_name'] ?? 'Unnamed Patient',
      ageSex: json['age_sex'] ?? '',
      room: json['room'] ?? '',
      weightKg: json['weight_kg'] != null
          ? (json['weight_kg'] as num).toDouble()
          : null,
      dateTimeStr: json['date_time_str'] ?? '',
      doctorName: json['doctor_name'] ?? 'FREOMEL RYAN E. JANUTO, MD',
      licenseNo: json['license_no'] ?? '145966',
      attendingEmPhysician: json['attending_em_physician'] ?? '',
      orderSet: DoctorOrderSet.fromJson(
          Map<String, dynamic>.from(json['order_set'] ?? {})),
      savedAtIso: json['saved_at_iso'] ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'facility_title': facilityTitle,
        'patient_name': patientName,
        'age_sex': ageSex,
        'room': room,
        'weight_kg': weightKg,
        'date_time_str': dateTimeStr,
        'doctor_name': doctorName,
        'license_no': licenseNo,
        'attending_em_physician': attendingEmPhysician,
        'order_set': orderSet.toJson(),
        'saved_at_iso': savedAtIso,
      };
}

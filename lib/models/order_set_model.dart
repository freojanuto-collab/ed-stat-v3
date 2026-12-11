class DoctorOrderSet {
  final String id;
  final String title;
  final String category;
  final bool isEmergency;
  final String updatedAt;
  final String triageCategory;
  final List<String> highRiskRedSigns;
  final Map<String, String> primarySurvey;
  final Map<String, String> secondarySurvey;
  final String workingImpression;
  final String coManagement; // "Physician name, Service"
  final Map<String, String> admission;
  final Map<String, String> nursing;
  final List<String> ivFluids;
  final List<String> labsSelected;
  final List<String> statMedications;
  final List<String> maintenanceMedications;
  final List<String> specialOrders;
  final String reassessmentNote;
  final String wof;
  final String referrals;
  final bool attendingInformedChecked;
  final String attendingInformedName;
  final String attendingInformedTime;

  DoctorOrderSet({
    required this.id,
    required this.title,
    required this.category,
    required this.isEmergency,
    required this.updatedAt,
    this.triageCategory = 'Red',
    this.highRiskRedSigns = const [],
    required this.primarySurvey,
    required this.secondarySurvey,
    required this.workingImpression,
    this.coManagement = '',
    required this.admission,
    required this.nursing,
    required this.ivFluids,
    required this.labsSelected,
    required this.statMedications,
    required this.maintenanceMedications,
    required this.specialOrders,
    this.reassessmentNote = '',
    required this.wof,
    required this.referrals,
    this.attendingInformedChecked = false,
    this.attendingInformedName = '',
    this.attendingInformedTime = '',
  });

  DoctorOrderSet copyWith({
    String? id,
    String? title,
    String? category,
    bool? isEmergency,
    String? triageCategory,
    List<String>? highRiskRedSigns,
    Map<String, String>? primarySurvey,
    Map<String, String>? secondarySurvey,
    String? workingImpression,
    String? coManagement,
    Map<String, String>? admission,
    Map<String, String>? nursing,
    List<String>? ivFluids,
    List<String>? labsSelected,
    List<String>? statMedications,
    List<String>? maintenanceMedications,
    List<String>? specialOrders,
    String? reassessmentNote,
    String? wof,
    String? referrals,
    bool? attendingInformedChecked,
    String? attendingInformedName,
    String? attendingInformedTime,
  }) {
    return DoctorOrderSet(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      isEmergency: isEmergency ?? this.isEmergency,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      triageCategory: triageCategory ?? this.triageCategory,
      highRiskRedSigns:
          highRiskRedSigns ?? List<String>.from(this.highRiskRedSigns),
      primarySurvey:
          primarySurvey ?? Map<String, String>.from(this.primarySurvey),
      secondarySurvey:
          secondarySurvey ?? Map<String, String>.from(this.secondarySurvey),
      workingImpression: workingImpression ?? this.workingImpression,
      coManagement: coManagement ?? this.coManagement,
      admission: admission ?? Map<String, String>.from(this.admission),
      nursing: nursing ?? Map<String, String>.from(this.nursing),
      ivFluids: ivFluids ?? List<String>.from(this.ivFluids),
      labsSelected: labsSelected ?? List<String>.from(this.labsSelected),
      statMedications:
          statMedications ?? List<String>.from(this.statMedications),
      maintenanceMedications:
          List<String>.from(this.maintenanceMedications),
      specialOrders: specialOrders ?? List<String>.from(this.specialOrders),
      reassessmentNote: reassessmentNote ?? this.reassessmentNote,
      wof: wof ?? this.wof,
      referrals: referrals ?? this.referrals,
      attendingInformedChecked:
          attendingInformedChecked ?? this.attendingInformedChecked,
      attendingInformedName:
          attendingInformedName ?? this.attendingInformedName,
      attendingInformedTime:
          attendingInformedTime ?? this.attendingInformedTime,
    );
  }

  factory DoctorOrderSet.fromJson(Map<String, dynamic> json) {
    final rawSec = json['secondary_survey'];
    Map<String, String> secMap;
    if (rawSec is Map) {
      secMap = Map<String, String>.from(rawSec);
    } else {
      secMap = {
        'symptoms': rawSec?.toString() ?? '',
        'allergies': 'NKDA',
        'medications': '',
        'past_history': '',
        'last_meal': '',
        'events': '',
      };
    }

    return DoctorOrderSet(
      id: json['id'] ?? '',
      title: json['title'] ?? 'Untitled Order Set',
      category: json['category'] ?? 'Emergency',
      isEmergency: json['is_emergency'] ?? true,
      updatedAt: json['updated_at'] ?? DateTime.now().toUtc().toIso8601String(),
      triageCategory: json['triage_category'] ??
          ((json['is_emergency'] ?? true) ? 'Red' : 'Green'),
      highRiskRedSigns: List<String>.from(json['high_risk_red_signs'] ?? []),
      primarySurvey: Map<String, String>.from(json['primary_survey'] ?? {}),
      secondarySurvey: secMap,
      workingImpression: json['working_impression'] ?? '',
      coManagement: json['co_management'] ?? '',
      admission: Map<String, String>.from(json['admission'] ?? {}),
      nursing: Map<String, String>.from(json['nursing'] ?? {}),
      ivFluids: List<String>.from(json['iv_fluids'] ?? []),
      labsSelected: List<String>.from(json['labs_selected'] ?? []),
      statMedications: List<String>.from(json['stat_medications'] ?? []),
      maintenanceMedications:
          List<String>.from(json['maintenance_medications'] ?? []),
      specialOrders: List<String>.from(json['special_orders'] ?? []),
      reassessmentNote: json['reassessment_note'] ?? '',
      wof: json['wof'] ?? '',
      referrals: json['referrals'] ?? '',
      attendingInformedChecked: json['attending_informed_checked'] ?? false,
      attendingInformedName: json['attending_informed_name'] ?? '',
      attendingInformedTime: json['attending_informed_time'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'is_emergency': isEmergency,
        'updated_at': updatedAt,
        'triage_category': triageCategory,
        'high_risk_red_signs': highRiskRedSigns,
        'primary_survey': primarySurvey,
        'secondary_survey': secondarySurvey,
        'working_impression': workingImpression,
        'co_management': coManagement,
        'admission': admission,
        'nursing': nursing,
        'iv_fluids': ivFluids,
        'labs_selected': labsSelected,
        'stat_medications': statMedications,
        'maintenance_medications': maintenanceMedications,
        'special_orders': specialOrders,
        'reassessment_note': reassessmentNote,
        'wof': wof,
        'referrals': referrals,
        'attending_informed_checked': attendingInformedChecked,
        'attending_informed_name': attendingInformedName,
        'attending_informed_time': attendingInformedTime,
      };

  static String resolveWeightTokens(String text, double? weightKg) {
    if (weightKg == null || weightKg <= 0) {
      return text.replaceAll(RegExp(r'\{WEIGHT\*[0-9.]+\}'), '___');
    }
    return text.replaceAllMapped(RegExp(r'\{WEIGHT\*([0-9.]+)\}'), (match) {
      final factor = double.tryParse(match.group(1) ?? '1') ?? 1.0;
      final val = weightKg * factor;
      return val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(1);
    });
  }
}

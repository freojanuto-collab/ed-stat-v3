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
  final String coManagement;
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
          maintenanceMedications ?? List<String>.from(this.maintenanceMedications),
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

  static String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    if (value is List) {
      final parts = value
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
      return parts.isEmpty ? fallback : parts.join(', ');
    }
    final text = value.toString();
    return text.isEmpty ? fallback : text;
  }

  static Map<String, String> _asStringMap(
    dynamic raw, {
    Map<String, String> fallback = const {},
  }) {
    if (raw is! Map) return Map<String, String>.from(fallback);
    return raw.map(
      (key, value) => MapEntry(key.toString(), _asString(value)),
    );
  }

  factory DoctorOrderSet.fromJson(Map<String, dynamic> json) {
    final rawSec = json['secondary_survey'];
    final secMap = rawSec is Map
        ? _asStringMap(rawSec)
        : <String, String>{
            'symptoms': _asString(rawSec),
            'allergies': 'NKDA',
            'medications': '',
            'past_history': '',
            'last_meal': '',
            'events': '',
          };

    return DoctorOrderSet(
      id: _asString(json['id']),
      title: _asString(json['title'], fallback: 'Untitled Order Set'),
      category: _asString(json['category'], fallback: 'Emergency'),
      isEmergency: json['is_emergency'] ?? true,
      updatedAt: _asString(
        json['updated_at'],
        fallback: DateTime.now().toUtc().toIso8601String(),
      ),
      triageCategory: _asString(
        json['triage_category'],
        fallback: (json['is_emergency'] ?? true) ? 'Red' : 'Green',
      ),
      highRiskRedSigns: List<String>.from(json['high_risk_red_signs'] ?? []),
      primarySurvey: _asStringMap(json['primary_survey']),
      secondarySurvey: secMap,
      workingImpression: _asString(json['working_impression']),
      coManagement: _asString(json['co_management']),
      admission: _asStringMap(json['admission']),
      nursing: _asStringMap(json['nursing']),
      ivFluids: List<String>.from(json['iv_fluids'] ?? []),
      labsSelected: List<String>.from(json['labs_selected'] ?? []),
      statMedications: List<String>.from(json['stat_medications'] ?? []),
      maintenanceMedications:
          List<String>.from(json['maintenance_medications'] ?? []),
      specialOrders: List<String>.from(json['special_orders'] ?? []),
      reassessmentNote: _asString(json['reassessment_note']),
      wof: _asString(json['wof']),
      referrals: _asString(json['referrals']),
      attendingInformedChecked: json['attending_informed_checked'] ?? false,
      attendingInformedName: _asString(json['attending_informed_name']),
      attendingInformedTime: _asString(json['attending_informed_time']),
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

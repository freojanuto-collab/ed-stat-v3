class CustomMedication {
  final String id;
  final String genericName;
  final String brandName;
  final String ageGroup;
  final String route;
  final double doseValue;
  final String doseUnit;
  final String frequency;
  final int dividesPerDay;
  final double maxDailyMg;
  final double stockMg;
  final double stockMl;
  final String diluent;
  final bool isEmergency;
  final List<String> contraindications;
  final String notes;
  final String updatedAt;

  CustomMedication copyWithId(String newId) => CustomMedication(
        id: newId,
        genericName: genericName,
        brandName: brandName,
        ageGroup: ageGroup,
        route: route,
        doseValue: doseValue,
        doseUnit: doseUnit,
        frequency: frequency,
        dividesPerDay: dividesPerDay,
        maxDailyMg: maxDailyMg,
        stockMg: stockMg,
        stockMl: stockMl,
        diluent: diluent,
        isEmergency: isEmergency,
        contraindications: contraindications,
        notes: notes,
        updatedAt: updatedAt,
      );

  CustomMedication({
    required this.id,
    required this.genericName,
    required this.brandName,
    required this.ageGroup,
    required this.route,
    required this.doseValue,
    required this.doseUnit,
    required this.frequency,
    required this.dividesPerDay,
    required this.maxDailyMg,
    required this.stockMg,
    required this.stockMl,
    required this.diluent,
    this.isEmergency = false,
    this.contraindications = const [],
    required this.notes,
    required this.updatedAt,
  });

  factory CustomMedication.fromJson(Map<String, dynamic> json) {
    return CustomMedication(
      id: json['id'] ?? '',
      genericName: json['generic_name'] ?? '',
      brandName: json['brand_name'] ?? '',
      ageGroup: json['age_group'] ?? 'Both',
      route: json['route'] ?? 'Syrup/Suspension',
      doseValue: (json['dose_value'] ?? 0).toDouble(),
      doseUnit: json['dose_unit'] ?? 'mg/kg/day',
      frequency: json['frequency'] ?? 'BID (q12h)',
      dividesPerDay: (json['divides_per_day'] ?? 1).toInt(),
      maxDailyMg: (json['max_daily_mg'] ?? 0).toDouble(),
      stockMg: (json['stock_mg'] ?? 250).toDouble(),
      stockMl: (json['stock_ml'] ?? 5).toDouble(),
      diluent: json['diluent'] ?? 'PO',
      isEmergency: json['is_emergency'] ?? false,
      contraindications: List<String>.from(json['contraindications'] ?? []),
      notes: json['notes'] ?? '',
      updatedAt: json['updated_at'] ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'generic_name': genericName,
        'brand_name': brandName,
        'age_group': ageGroup,
        'route': route,
        'dose_value': doseValue,
        'dose_unit': doseUnit,
        'frequency': frequency,
        'divides_per_day': dividesPerDay,
        'max_daily_mg': maxDailyMg,
        'stock_mg': stockMg,
        'stock_ml': stockMl,
        'diluent': diluent,
        'is_emergency': isEmergency,
        'contraindications': contraindications,
        'notes': notes,
        'updated_at': updatedAt,
      };
}

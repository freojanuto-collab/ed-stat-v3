class DoseCalculationResult {
  final double totalDailyMg;
  final double singleDoseMg;
  final double volumeMlPerDose;
  final String frequency;
  final bool exceedsAdultMax;
  final String formattedOrderLine;

  DoseCalculationResult({
    required this.totalDailyMg,
    required this.singleDoseMg,
    required this.volumeMlPerDose,
    required this.frequency,
    required this.exceedsAdultMax,
    required this.formattedOrderLine,
  });
}

class DripCalculationResult {
  final double concentrationMcgPerMl;
  final double rateCcPerHour;
  final double rateGttsPerMin;
  final String formattedOrderLine;

  DripCalculationResult({
    required this.concentrationMcgPerMl,
    required this.rateCcPerHour,
    required this.rateGttsPerMin,
    required this.formattedOrderLine,
  });
}

class DoseCalculatorService {
  static DoseCalculationResult calculateWeightDose({
    required String drugName,
    required double weightKg,
    required double doseValue,
    required bool isPerDay,
    required int dividesPerDay,
    required String frequencyLabel,
    required double stockMg,
    required double stockMl,
    required double maxDailyMg,
    required String routeLabel,
  }) {
    final safeDivides = dividesPerDay <= 0 ? 1 : dividesPerDay;
    double rawDailyMg = isPerDay
        ? (weightKg * doseValue)
        : (weightKg * doseValue * safeDivides);
    bool capped = maxDailyMg > 0 && rawDailyMg > maxDailyMg;
    double effectiveDailyMg = capped ? maxDailyMg : rawDailyMg;
    double singleMg = isPerDay
        ? (effectiveDailyMg / safeDivides)
        : (capped ? maxDailyMg / safeDivides : weightKg * doseValue);

    double mlPerDose = (stockMg > 0) ? (singleMg / stockMg) * stockMl : 0.0;

    final mlRounded = mlPerDose.toStringAsFixed(1);
    final mgRounded = singleMg.toStringAsFixed(1);

    final orderLine =
        "$drugName ($stockMg mg/${stockMl.toInt()} mL): Give $mlRounded mL ($mgRounded mg) $routeLabel $frequencyLabel";

    return DoseCalculationResult(
      totalDailyMg: effectiveDailyMg,
      singleDoseMg: singleMg,
      volumeMlPerDose: mlPerDose,
      frequency: frequencyLabel,
      exceedsAdultMax: capped,
      formattedOrderLine: orderLine,
    );
  }

  static DripCalculationResult calculateInfusionDrip({
    required String drugName,
    required double weightKg,
    required double desiredDose,
    required String doseUnit,
    required double bagDrugMgOrUnits,
    required double bagVolumeMl,
    required String diluentName,
    int dropFactor = 60,
  }) {
    double ccPerHr = 0.0;
    final safeVol = bagVolumeMl <= 0 ? 100.0 : bagVolumeMl;
    double concMcgPerMl = (bagDrugMgOrUnits * 1000.0) / safeVol;

    switch (doseUnit) {
      case 'mcg/kg/min':
        ccPerHr = (desiredDose * weightKg * 60.0) / concMcgPerMl;
        break;
      case 'mcg/min':
        ccPerHr = (desiredDose * 60.0) / concMcgPerMl;
        break;
      case 'mcg/hr':
        double mcgPerMl = bagDrugMgOrUnits / safeVol;
        ccPerHr = mcgPerMl > 0 ? desiredDose / mcgPerMl : 0.0;
        break;
      case 'mg/hr':
        double mgPerMl = bagDrugMgOrUnits / safeVol;
        ccPerHr = mgPerMl > 0 ? desiredDose / mgPerMl : 0.0;
        break;
      case 'Units/hr':
        double unitsPerMl = bagDrugMgOrUnits / safeVol;
        ccPerHr = unitsPerMl > 0 ? desiredDose / unitsPerMl : 0.0;
        break;
    }

    double gttsPerMin = (ccPerHr * dropFactor) / 60.0;
    final ccRounded = ccPerHr.toStringAsFixed(1);

    final orderLine =
        "$drugName ($bagDrugMgOrUnits in ${safeVol.toInt()} mL $diluentName): Run at $ccRounded cc/hr ($desiredDose $doseUnit)";

    return DripCalculationResult(
      concentrationMcgPerMl: concMcgPerMl,
      rateCcPerHour: ccPerHr,
      rateGttsPerMin: gttsPerMin,
      formattedOrderLine: orderLine,
    );
  }

  static double calculateHollidaySegarCcHr(double weightKg) {
    if (weightKg <= 0) return 0.0;
    if (weightKg <= 10) return weightKg * 4.0;
    if (weightKg <= 20) return 40.0 + ((weightKg - 10.0) * 2.0);
    return 60.0 + ((weightKg - 20.0) * 1.0);
  }
}

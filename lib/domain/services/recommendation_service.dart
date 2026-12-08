import '../models/property.dart';

class RecommendationService {
  const RecommendationService();

  /// SAW score: rating 40%, affordability 35%, facilities 25%.
  List<Property> rank(
    List<Property> properties, {
    required int budget,
    Set<String> preferredFacilities = const {},
  }) {
    if (properties.isEmpty) return const [];
    final positivePrices = properties
        .map((p) => p.monthlyPrice)
        .where((price) => price > 0)
        .toList();
    final cheapest = positivePrices.isEmpty
        ? 1
        : positivePrices.reduce((a, b) => a < b ? a : b);
    return [...properties]..sort(
      (a, b) => _score(
        b,
        budget,
        cheapest,
        preferredFacilities,
      ).compareTo(_score(a, budget, cheapest, preferredFacilities)),
    );
  }

  double _score(
    Property property,
    int budget,
    int cheapest,
    Set<String> preferred,
  ) {
    final rating = (property.rating / 5).clamp(0, 1).toDouble();
    final affordability =
        property.monthlyPrice <= 0 ||
            (budget > 0 && property.monthlyPrice > budget)
        ? 0.0
        : (cheapest / property.monthlyPrice).clamp(0, 1).toDouble();
    final facilities = preferred.isEmpty
        ? 0.0
        : property.facilities.where(preferred.contains).length /
              preferred.length;
    return rating * .40 + affordability * .35 + facilities * .25;
  }
}

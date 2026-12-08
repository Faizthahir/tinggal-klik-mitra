import 'package:flutter_test/flutter_test.dart';
import 'package:tinggal_klik_mitra/domain/models/property.dart';
import 'package:tinggal_klik_mitra/domain/services/recommendation_service.dart';

void main() {
  test('SAW ranks strong rating and matching facilities ahead', () {
    const candidates = [
      Property(
        id: 'a',
        name: 'A',
        address: '',
        district: '',
        type: 'campur',
        monthlyPrice: 700000,
        rating: 4.9,
        facilities: ['wifi', 'ac'],
      ),
      Property(
        id: 'b',
        name: 'B',
        address: '',
        district: '',
        type: 'campur',
        monthlyPrice: 500000,
        rating: 3.2,
        facilities: ['wifi'],
      ),
    ];
    final result = const RecommendationService().rank(
      candidates,
      budget: 800000,
      preferredFacilities: {'wifi', 'ac'},
    );
    expect(result.first.id, 'a');
  });
}

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';

abstract interface class SurveyRepository {
  Future<String> schedule(String propertyId, DateTime dateTime, String notes);
}

class DemoSurveyRepository implements SurveyRepository {
  @override
  Future<String> schedule(
    String propertyId,
    DateTime dateTime,
    String notes,
  ) async => 'demo-survey-${DateTime.now().millisecondsSinceEpoch}';
}

class SupabaseSurveyRepository implements SurveyRepository {
  SupabaseSurveyRepository(this.client);
  final SupabaseClient client;
  factory SupabaseSurveyRepository.create() =>
      SupabaseSurveyRepository(Supabase.instance.client);
  @override
  Future<String> schedule(
    String propertyId,
    DateTime dateTime,
    String notes,
  ) async => (await client.rpc(
    'create_survey',
    params: {
      'p_property_id': propertyId,
      'p_scheduled_at': dateTime.toUtc().toIso8601String(),
      'p_notes': notes,
    },
  )).toString();
}

SurveyRepository makeSurveyRepository() => AppConfig.useMockData
    ? DemoSurveyRepository()
    : SupabaseSurveyRepository.create();

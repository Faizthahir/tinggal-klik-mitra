import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme_mode.dart';
import 'data/repositories/mock_auth_repository.dart';
import 'data/repositories/supabase_auth_repository.dart';
import 'domain/providers/auth_provider.dart';
import 'domain/providers/owner_property_selection.dart';
import 'data/repositories/property_repository.dart';
import 'data/repositories/owner_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/chat_repository.dart';
import 'data/repositories/admin_repository.dart';
import 'data/repositories/invoice_repository.dart';
import 'data/repositories/survey_repository.dart';
import 'data/repositories/payment_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await loadAppThemeMode();
  final repository = AppConfig.useMockData
      ? MockAuthRepository()
      : await SupabaseAuthRepository.initialize();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(repository)..restoreSession(),
        ),
        ChangeNotifierProvider(create: (_) => OwnerPropertySelection()),
        Provider<PropertyRepository>(create: (_) => makePropertyRepository()),
        Provider<OwnerRepository>(create: (_) => makeOwnerRepository()),
        Provider<BookingRepository>(create: (_) => makeBookingRepository()),
        Provider<ChatRepository>(create: (_) => makeChatRepository()),
        Provider<AdminRepository>(create: (_) => makeAdminRepository()),
        Provider<InvoiceRepository>(create: (_) => makeInvoiceRepository()),
        Provider<SurveyRepository>(create: (_) => makeSurveyRepository()),
        Provider<PaymentRepository>(create: (_) => makePaymentRepository()),
      ],
      child: const TinggalKlikApp(),
    ),
  );
}

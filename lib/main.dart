
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'app_routes.dart';
import 'app_services.dart';
import 'data.dart';
import 'repositories/firestore_stock_history_repository.dart';
import 'screens/ai_review_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/handover_screen.dart';
import 'screens/login_screen.dart';
import 'screens/report_history_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/stock_screen.dart';
import 'screens/tasks_screen.dart';
import 'services/ai_service.dart';
import 'services/cloud_ai_service.dart';
import 'services/handover_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // The approver and the AI limit follow whoever is signed in (FR13, NFR13).

  // The approver and the AI limit follow whoever is signed in (FR13, NFR13).
  // Stock history reads the real sessions FR1-FR3 saves (FR4).
  AppServices.instance = AppServices.production(
    userId: _signedInUserId,
    approverName: _signedInName,
    aiService: _aiServiceForThisRun(),
    handoverService: HandoverService(),
    stockHistory: FirestoreStockHistoryRepository(),
  );

  // Test runs only: start with no demo tasks or activities, so a test case
  // contains only what the tester adds. Off by default, so normal runs, the
  // demo and the tests are unchanged:
  //   flutter run -d chrome --dart-define=CLEAN_TEST_DATA=true
  if (const bool.fromEnvironment('CLEAN_TEST_DATA')) {
    AppData.tasks.clear();
    AppData.activities.clear();
  }

  runApp(const ClinicOpsApp());
}

/// The real AI (the Cloud Function) is used only when the run says where the
/// Firebase emulator is, for example:
///   flutter run -d windows --dart-define=FUNCTIONS_EMULATOR_HOST=127.0.0.1
///   flutter run -d EMULATOR_ID --dart-define=FUNCTIONS_EMULATOR_HOST=10.0.2.2
/// Without it the offline demo is used, so everyone else's runs and the tests
/// are unchanged. Returns null for the demo.
AiService? _aiServiceForThisRun() {
  const host = String.fromEnvironment('FUNCTIONS_EMULATOR_HOST');
  if (host.isEmpty) return null;
  return CloudAiService(
    endpoint: CloudAiService.emulatorEndpoint(
      host: host,
      projectId: Firebase.app().options.projectId,
    ),
    idToken: () async {
      final user = FirebaseAuth.instance.currentUser;
      return user == null ? null : await user.getIdToken();
    },
  );
}

String _signedInUserId() =>
    FirebaseAuth.instance.currentUser?.uid ?? 'unknown-user';

/// Display name if the account has one, otherwise the email. Empty when
/// nobody is signed in, which stops an approval instead of saving a wrong name.
String _signedInName() {
  final user = FirebaseAuth.instance.currentUser;
  final name = user?.displayName?.trim();
  if (name != null && name.isNotEmpty) return name;
  return user?.email?.trim() ?? '';
}

class ClinicOpsApp extends StatelessWidget {
  const ClinicOpsApp({super.key, this.isAuthenticated});

  final bool Function()? isAuthenticated;

  @override
  Widget build(BuildContext context) {
    return Provider<AppServices>.value(
      value: AppServices.instance,
      child: MaterialApp(
        title: 'ClinicOps',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00695C)),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        initialRoute: AppRoutes.login,
        onGenerateRoute: (settings) {
          final authenticated =
              isAuthenticated?.call() ??
              (FirebaseAuth.instance.currentUser != null);

          final routeName = settings.name;

          if (!authenticated && routeName != AppRoutes.login) {
            return MaterialPageRoute(
              builder: (_) => const LoginScreen(),
              settings: const RouteSettings(name: AppRoutes.login),
            );
          }

          if (authenticated && routeName == AppRoutes.login) {
            return MaterialPageRoute(
              builder: (_) => const DashboardScreen(),
              settings: const RouteSettings(name: AppRoutes.dashboard),
            );
          }

          switch (routeName) {
            case AppRoutes.login:
              return MaterialPageRoute(
                builder: (_) => const LoginScreen(),
                settings: settings,
              );

            case AppRoutes.dashboard:
              return MaterialPageRoute(
                builder: (_) => const DashboardScreen(),
                settings: settings,
              );

            case AppRoutes.stock:
              return MaterialPageRoute(
                builder: (_) => const StockScreen(),
                settings: settings,
              );

            case AppRoutes.tasks:
              return MaterialPageRoute(
                builder: (_) => const TasksScreen(),
                settings: settings,
              );

            case AppRoutes.handover:
              return MaterialPageRoute(
                builder: (_) => const HandoverScreen(),
                settings: settings,
              );

            case AppRoutes.reports:
              return MaterialPageRoute(
                builder: (_) => const ReportsScreen(),
                settings: settings,
              );

            case AppRoutes.aiReview:
              return MaterialPageRoute(
                builder: (_) => const AiReviewScreen(),
                settings: settings,
              );

            case AppRoutes.reportHistory:
              return MaterialPageRoute(
                builder: (_) => const ReportHistoryScreen(),
                settings: settings,
              );

            default:
              return MaterialPageRoute(
                builder: (_) => authenticated
                    ? const DashboardScreen()
                    : const LoginScreen(),
              );
          }
        },
      ),
    );
  }
}

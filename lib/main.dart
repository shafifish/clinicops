
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'app_routes.dart';
import 'app_services.dart';
import 'screens/ai_review_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/handover_screen.dart';
import 'screens/login_screen.dart';
import 'screens/report_history_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/stock_screen.dart';
import 'screens/tasks_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const ClinicOpsApp());
}

class ClinicOpsApp extends StatelessWidget {
  const ClinicOpsApp({
    super.key,
    this.isAuthenticated,
  });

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
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF00695C),
          ),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        initialRoute: AppRoutes.login,
        onGenerateRoute: (settings) {
          final authenticated = isAuthenticated?.call() ??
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

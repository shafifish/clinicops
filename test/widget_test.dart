
import 'package:clinicops/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

bool _signedOut() => false;

void main() {
  testWidgets('login screen displays and validates empty credentials', (
    tester,
  ) async {
    await tester.pumpWidget(
      ClinicOpsApp(isAuthenticated: _signedOut),
    );

    expect(find.text('ClinicOps'), findsOneWidget);
    expect(find.text('Klinik Naluri'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(
      find.text('Enter your email and password'),
      findsOneWidget,
    );
  });
}

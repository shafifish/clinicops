import 'package:clinicops/app_services.dart';
import 'package:clinicops/services/demo_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(AppServices.reset);

  test('the demo setup uses fixed demo names', () {
    final services = AppServices.demo();
    expect(services.userId, 'demo-user');
    expect(services.approverName, 'Siti');
  });

  test('user and approver are read each time, so they follow sign-in', () {
    var uid = 'user-a';
    var name = 'Aminah';
    final services = AppServices.demo(
      userId: () => uid,
      approverName: () => name,
    );
    expect(services.userId, 'user-a');
    expect(services.approverName, 'Aminah');

    uid = 'user-b';
    name = '';
    expect(services.userId, 'user-b');
    expect(services.approverName, '');
  });

  test('a new report is dated today', () {
    final now = DateTime.now();
    final date = AppServices.reportDate;
    expect(date.year, now.year);
    expect(date.month, now.month);
    expect(date.day, now.day);
  });

  test('reset puts back the plain demo setup', () {
    AppServices.instance = AppServices.demo(approverName: () => 'Someone');
    AppServices.reset();
    expect(AppServices.instance.approverName, 'Siti');
  });

  test('the offline demo AI is used unless another service is given', () {
    expect(AppServices.demo().aiService, isA<DemoAiService>());
    const other = DemoAiService(delay: Duration.zero);
    expect(AppServices.demo(aiService: other).aiService, same(other));
  });
}

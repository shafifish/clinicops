import 'dart:async';
import 'dart:convert';

import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_payload.dart';
import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/services/ai_service.dart';
import 'package:clinicops/services/cloud_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

AiPayload payload() => const AiPayloadBuilder().build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: [
        {
          'medicine': 'Loratadine 10mg',
          'expected': 20,
          'counted': 22,
          'author': 'Siti',
        }
      ],
    );

final endpoint = CloudAiService.emulatorEndpoint(
  host: '127.0.0.1',
  projectId: 'demo-project',
);

CloudAiService serviceFor(
  MockClient client, {
  Future<String?> Function()? token,
  Duration timeout = const Duration(seconds: 5),
}) =>
    CloudAiService(
      endpoint: endpoint,
      idToken: token ?? () async => 'test-token',
      client: client,
      timeout: timeout,
    );

http.Response reply(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

class _TrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw UnimplementedError();

  @override
  void close() {
    closed = true;
  }
}

Future<String> messageOf(Future<String> call) async {
  try {
    await call;
  } on AiServiceException catch (e) {
    return e.message;
  }
  fail('expected an AiServiceException');
}

void main() {
  test('emulator address is built from host and project id', () {
    expect(
      endpoint.toString(),
      'http://127.0.0.1:5001/demo-project/us-central1/generateAiDraft',
    );
  });

  test('success returns the text and sends the token and only the payload', () async {
    late http.Request seen;
    final service = serviceFor(MockClient((request) async {
      seen = request;
      return reply(200, {
        'result': {'text': 'Stock\nLoratadine 10mg expected 20, counted 22.'},
      });
    }));

    final text = await service.generate(payload());

    expect(text, startsWith('Stock'));
    expect(seen.method, 'POST');
    expect(seen.url, endpoint);
    expect(seen.headers['Authorization'], 'Bearer test-token');
    final sent = jsonDecode(seen.body) as Map<String, dynamic>;
    expect(sent.keys, ['data']);
    expect(sent['data'], payload().toJson());
    expect(seen.body, isNot(contains('Siti'))); // allow-list (NFR12)
  });

  test('no sign-in: refused before any request is made', () async {
    var called = false;
    final service = serviceFor(
      MockClient((request) async {
        called = true;
        return reply(200, {});
      }),
      token: () async => null,
    );
    expect(await messageOf(service.generate(payload())), 'Please sign in again.');
    expect(called, isFalse);
  });

  final reasons = <String, String>{
    'ai-busy': 'busy',
    'limit-reached': 'used all your AI requests',
    'timeout': 'too long',
    'invalid-reply': 'did not match the records',
    'unauthenticated': 'sign in',
    'no-records': 'no records',
  };
  reasons.forEach((reason, wording) {
    test('server reason "$reason" gives plain wording', () async {
      final service = serviceFor(MockClient((request) async {
        return reply(503, {
          'error': {
            'status': 'UNAVAILABLE',
            'message': 'x',
            'details': {'reason': reason},
          },
        });
      }));
      expect(
        await messageOf(service.generate(payload())),
        contains(wording),
      );
    });
  });

  test('an unknown error gives the general message', () async {
    final service = serviceFor(MockClient((request) async {
      return reply(500, {
        'error': {'status': 'INTERNAL', 'message': 'x'},
      });
    }));
    expect(
      await messageOf(service.generate(payload())),
      contains('could not be reached'),
    );
  });

  test('a reply that is not JSON (for example a 404 page) gives the general message', () async {
    final service = serviceFor(MockClient((request) async {
      return http.Response('<html>Not found</html>', 404);
    }));
    expect(
      await messageOf(service.generate(payload())),
      contains('could not be reached'),
    );
  });

  test('a network failure gives the general message', () async {
    final service = serviceFor(MockClient((request) async {
      throw http.ClientException('connection refused');
    }));
    expect(
      await messageOf(service.generate(payload())),
      contains('could not be reached'),
    );
  });

  test('a 200 reply without text is reported as unexpected', () async {
    final service = serviceFor(MockClient((request) async {
      return reply(200, {'result': {}});
    }));
    expect(
      await messageOf(service.generate(payload())),
      contains('unexpected reply'),
    );
  });

  test('a slow server ends in a TimeoutException (NFR11)', () async {
    final service = serviceFor(
      MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return reply(200, {
          'result': {'text': 'late'},
        });
      }),
      timeout: const Duration(milliseconds: 20),
    );
    await expectLater(
      service.generate(payload()),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('emulator host must be a plain host name or IPv4 address', () {
    for (final good in ['127.0.0.1', '10.0.2.2', 'localhost', 'my-laptop.local']) {
      expect(
        CloudAiService.emulatorEndpoint(host: good, projectId: 'demo-project').host,
        good,
        reason: good,
      );
    }
    for (final bad in [
      '',
      'http://127.0.0.1',
      '127.0.0.1:5001',
      '127.0.0.1/',
      'a b',
      'evil.com/x',
      'host?x=1',
      '-bad',
      'bad-',
    ]) {
      expect(
        () => CloudAiService.emulatorEndpoint(host: bad, projectId: 'demo-project'),
        throwsArgumentError,
        reason: bad,
      );
    }
  });

  test('port, project id and region are checked too', () {
    expect(
      () => CloudAiService.emulatorEndpoint(host: 'localhost', projectId: 'p', port: 0),
      throwsArgumentError,
    );
    expect(
      () => CloudAiService.emulatorEndpoint(host: 'localhost', projectId: 'p', port: 70000),
      throwsArgumentError,
    );
    expect(
      () => CloudAiService.emulatorEndpoint(host: 'localhost', projectId: 'Bad_Id'),
      throwsArgumentError,
    );
    expect(
      () => CloudAiService.emulatorEndpoint(host: 'localhost', projectId: 'p', region: 'a/b'),
      throwsArgumentError,
    );
    expect(
      CloudAiService.emulatorEndpoint(host: 'localhost', projectId: 'clinicops-a7aa2')
          .toString(),
      'http://localhost:5001/clinicops-a7aa2/us-central1/generateAiDraft',
    );
  });

  test('close() does not close a client that was passed in', () {
    final client = _TrackingClient();
    CloudAiService(endpoint: endpoint, idToken: () async => 't', client: client)
        .close();
    expect(client.closed, isFalse);
  });

  test('close() is safe on a service that made its own client, even twice', () {
    final service = CloudAiService(endpoint: endpoint, idToken: () async => 't');
    service.close();
    service.close();
  });
}

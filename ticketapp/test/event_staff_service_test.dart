import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ticketapp/api_client.dart';
import 'package:ticketapp/auth_token_storage.dart';
import 'package:ticketapp/event_staff_service.dart';

class _Tokens implements TokenStore {
  @override
  Future<String?> accessToken() async => 'staff-test-access';

  @override
  Future<String?> refreshToken() async => null;

  @override
  Future<void> clear() async {}

  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {}
}

const _event = '11111111-1111-4111-8111-111111111111';
const _assignment = '22222222-2222-4222-8222-222222222222';
const _user = '33333333-3333-4333-8333-333333333333';
const _otherEvent = '44444444-4444-4444-8444-444444444444';

Map<String, dynamic> _member([String role = 'checkin_staff']) => {
  'id': _assignment,
  'event_id': _event,
  'user_id': _user,
  'role': role,
  'full_name': 'Әлия Ғалымқызы',
  'email': 'aliya@example.com',
};

http.Response _json(dynamic value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json'},
);

ApiClient _client(Future<http.Response> Function(http.Request) respond) =>
    ApiClient(
      baseUrl: 'https://fixture.invalid/api/v1',
      transport: MockClient(respond),
      storage: _Tokens(),
    );

void main() {
  test('staff list, email assignment and removal use the actual authenticated routes', () async {
    final requests = <http.Request>[];
    final client = _client((request) async {
      requests.add(request);
      if (request.method == 'GET') return _json([_member()]);
      if (request.method == 'POST') return _json(_member('support_staff'), 201);
      return http.Response('', 204);
    });
    addTearDown(client.dispose);
    final service = EventStaffService(client: client);
    expect(await service.listStaff(_event), [_member()]);
    expect(
      (await service.addStaff(
        _event,
        email: '  aliya@example.com  ',
        role: 'support_staff',
      ))['role'],
      'support_staff',
    );
    await service.removeStaff(_event, _user);
    expect(requests.map((request) => request.method), [
      'GET',
      'POST',
      'DELETE',
    ]);
    expect(requests[0].url.path, '/api/v1/events/$_event/staff');
    expect(requests[1].url.path, '/api/v1/events/$_event/staff');
    expect(jsonDecode(requests[1].body), {
      'email': 'aliya@example.com',
      'role': 'support_staff',
    });
    expect(requests[2].url.path, '/api/v1/events/$_event/staff/$_user');
    expect(requests[2].body, isEmpty);
    expect(
      requests.every(
        (request) =>
            request.headers['Authorization'] == 'Bearer staff-test-access',
      ),
      isTrue,
    );
    expect(
      requests.any((request) => request.url.path.contains('/users')),
      isFalse,
    );
  });

  test(
    'all backend roles are readable and unexpected fields are not copied',
    () async {
      final client = _client(
        (_) async => _json(
          EventStaffService.roles
              .map(
                (role) => {
                  ..._member(role),
                  'password_hash': 'must-not-be-copied',
                },
              )
              .toList(),
        ),
      );
      addTearDown(client.dispose);
      final records = await EventStaffService(client: client).listStaff(_event);
      expect(records.map((record) => record['role']), EventStaffService.roles);
      expect(
        records.every((record) => !record.containsKey('password_hash')),
        isTrue,
      );
    },
  );

  test(
    'invalid UUIDs, malformed email and owner assignment never issue a request',
    () async {
      var calls = 0;
      final client = _client((_) async {
        calls++;
        return _json(_member());
      });
      addTearDown(client.dispose);
      final service = EventStaffService(client: client);
      final invalid = throwsA(
        isA<ApiException>().having((error) => error.statusCode, 'status', 400),
      );
      await expectLater(service.listStaff('../users/me'), invalid);
      await expectLater(
        service.removeStaff(_event, '../another-user'),
        invalid,
      );
      await expectLater(
        service.addStaff(_event, email: 'not-an-email', role: 'manager'),
        invalid,
      );
      await expectLater(
        service.addStaff(_event, email: 'aliya@example.com', role: 'owner'),
        invalid,
      );
      await expectLater(
        service.addStaff(_event, email: 'aliya@example.com', role: 'admin'),
        invalid,
      );
      expect(calls, 0);
    },
  );

  test('mixed-case UUID references are canonicalized without changing names or emails', () async {
    const eventId = 'abcdefab-1111-4111-8111-111111111111';
    late http.Request sent;
    final client = _client((request) async {
      sent = request;
      return _json([
        {
          ..._member(),
          'event_id': eventId.toUpperCase(),
          'email': 'Aliya@Example.com',
        },
      ]);
    });
    addTearDown(client.dispose);
    final result = await EventStaffService(client: client)
        .listStaff(eventId.toUpperCase());
    expect(sent.url.path, '/api/v1/events/$eventId/staff');
    expect(result.single['event_id'], eventId);
    expect(result.single['full_name'], 'Әлия Ғалымқызы');
    expect(result.single['email'], 'Aliya@Example.com');
  });

  for (final status in [400, 403, 404, 409]) {
    test(
      'staff assignment preserves backend $status errors without replay',
      () async {
        var calls = 0;
        final client = _client((_) async {
          calls++;
          return _json({'detail': 'Canonical staff error $status'}, status);
        });
        addTearDown(client.dispose);
        await expectLater(
          EventStaffService(client: client)
              .addStaff(_event, email: 'aliya@example.com', role: 'manager'),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'status', status)
                .having(
                  (error) => error.message,
                  'message',
                  'Canonical staff error $status',
                ),
          ),
        );
        expect(calls, 1);
      },
    );
  }

  test('invalid lists and wrong-event records remain errors rather than an empty team', () async {
    final payloads = <dynamic>[
      {},
      [null],
      [
        {..._member(), 'event_id': _otherEvent},
      ],
      [
        {..._member(), 'user_id': null},
      ],
      [
        {..._member(), 'role': 'platform_admin'},
      ],
    ];
    for (final payload in payloads) {
      final client = _client((_) async => _json(payload));
      try {
        await expectLater(
          EventStaffService(client: client).listStaff(_event),
          throwsA(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'status',
              502,
            ),
          ),
        );
      } finally {
        client.dispose();
      }
    }
  });

  test('an unconfirmed assignment or removal is never reported as success or replayed', () async {
    var calls = 0;
    final client = _client((request) async {
      calls++;
      return request.method == 'POST'
          ? _json({'id': _assignment}, 201)
          : _json({'removed': true});
    });
    addTearDown(client.dispose);
    final service = EventStaffService(client: client);
    final invalid = throwsA(
      isA<ApiException>().having((error) => error.statusCode, 'status', 502),
    );
    await expectLater(
      service.addStaff(
        _event,
        email: 'aliya@example.com',
        role: 'checkin_staff',
      ),
      invalid,
    );
    await expectLater(service.removeStaff(_event, _user), invalid);
    expect(calls, 2);
  });

  for (final offline in [false, true]) {
    test(
      'uncertain ${offline ? 'network' : 'server'} write failures are not retried',
      () async {
        var calls = 0;
        final client = _client((_) async {
          calls++;
          if (offline) throw http.ClientException('offline');
          return _json({'detail': 'Internal context'}, 503);
        });
        addTearDown(client.dispose);
        await expectLater(
          EventStaffService(
            client: client,
          ).addStaff(_event, email: 'aliya@example.com', role: 'checkin_staff'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'status',
              offline ? 0 : 503,
            ),
          ),
        );
        expect(calls, 1);
      },
    );
  }
}

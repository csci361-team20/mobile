import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:ticketapp/api_client.dart';
import 'package:ticketapp/auth_token_storage.dart';
import 'package:ticketapp/current_user.dart';
import 'package:ticketapp/homepage.dart';

class _Tokens implements TokenStore {
  @override
  Future<String?> accessToken() async => 'access-token';
  @override
  Future<String?> refreshToken() async => 'refresh-token';
  @override
  Future<void> clear() async {}
  @override
  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {}
}

void main() {
  late ApiClient previous;
  late MockClient transport;
  setUp(() => previous = ApiClient.instance);
  tearDown(() {
    ApiClient.instance = previous;
    transport.close();
  });

  testWidgets(
    'managed events come from the API and manager cancellation remains hidden',
    (tester) async {
      const eventId = '287ba5f0-41da-45f8-8b87-7d22e9983d23';
      final event = <String, dynamic>{
        'id': eventId,
        'title': 'Real managed event',
        'status': 'draft',
        'lifecycle': 'upcoming',
        'my_role': 'manager',
        'capacity': 100,
        'start_at': '2027-01-01T14:00:00Z',
        'end_at': '2027-01-01T16:00:00Z',
        'seating_type': 'general_admission',
      };
      final calls = <String>[];
      transport = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        final Object payload;
        if (request.url.path.endsWith('/events/mine')) {
          payload = [event];
        } else if (request.url.path.endsWith('/ticket-types')) {
          payload = [];
        } else if (request.url.path.endsWith('/publish')) {
          payload = {...event, 'status': 'published'};
        } else {
          return http.Response('{"detail":"Unexpected test request"}', 404);
        }
        return http.Response(
          jsonEncode(payload),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      ApiClient.instance = ApiClient(
        transport: transport,
        storage: _Tokens(),
        baseUrl: 'https://fixture.invalid/api/v1',
      );
      final user = CurrentUser(
        id: 'user',
        email: 'manager@example.com',
        fullName: 'Event Manager',
        createdAt: DateTime(2026),
        isEmailVerified: true,
        isPlatformAdmin: false,
        preferredLanguage: 'en',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrganizersTab(user: user, onRefresh: () async => user),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Real managed event'), findsOneWidget);
      expect(find.text('Astana Jazz Night'), findsNothing);
      await tester.tap(find.text('Real managed event'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel event'), findsNothing);
      expect(find.text('Event team'), findsOneWidget);
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /api/v1/events/$eventId/publish'));
      expect(find.text('Unpublish'), findsOneWidget);
    },
  );

  testWidgets('owner adds and removes a QR checker from a managed event', (
    tester,
  ) async {
    const eventId = '287ba5f0-41da-45f8-8b87-7d22e9983d23';
    const staffPath = '/api/v1/events/$eventId/staff';
    const checkerId = '684f65eb-fcdf-4dae-8935-8db6b76b7cf9';
    const checkerEmail = 'door@example.com';
    final event = {
      'id': eventId,
      'title': 'Door team event',
      'status': 'cancelled',
      'lifecycle': 'cancelled',
      'my_role': 'owner',
      'capacity': 100,
    };
    final owner = {
      'id': 'fbab6a5f-8089-4c71-a7c6-38c020a725b4',
      'event_id': eventId,
      'user_id': '62a6246c-cef9-490e-a2cd-2c6d5d10e3b3',
      'full_name': 'Event Owner',
      'email': 'owner@example.com',
      'role': 'owner',
    };
    final checker = {
      'id': '60eaf6bd-7257-4f7a-9ba7-f08aef208742',
      'event_id': eventId,
      'user_id': checkerId,
      'full_name': 'Door Checker',
      'email': checkerEmail,
      'role': 'checkin_staff',
    };
    final team = [owner];
    final mutations = <String>[];
    transport = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST' && path == staffPath) {
        expect(jsonDecode(request.body), {
          'email': checkerEmail,
          'role': 'checkin_staff',
        });
        mutations.add('add');
        team.add(checker);
        return http.Response(jsonEncode(checker), 201);
      }
      if (request.method == 'DELETE' && path == '$staffPath/$checkerId') {
        mutations.add('remove');
        team.remove(checker);
        return http.Response('', 204);
      }
      if (request.method == 'GET') {
        if (path == staffPath) return http.Response(jsonEncode(team), 200);
        if (path.endsWith('/events/mine')) {
          return http.Response(jsonEncode([event]), 200);
        }
        if (path.endsWith('/ticket-types')) return http.Response('[]', 200);
      }
      return http.Response('{"detail":"Unexpected test request"}', 404);
    });
    ApiClient.instance = ApiClient(
      transport: transport,
      storage: _Tokens(),
      baseUrl: 'https://fixture.invalid/api/v1',
    );
    final user = CurrentUser(
      id: owner['user_id']!,
      email: owner['email']!,
      fullName: owner['full_name']!,
      createdAt: DateTime(2026),
      isEmailVerified: true,
      isPlatformAdmin: false,
      preferredLanguage: 'en',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrganizersTab(user: user, onRefresh: () async => user),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Door team event'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event team'));
    await tester.pumpAndSettle();

    final emailField = find.byKey(const ValueKey('event-staff-email'));
    final submit = find.byKey(const ValueKey('event-staff-add-submit'));
    await tester.ensureVisible(emailField);
    await tester.enterText(emailField, checkerEmail);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(mutations, ['add']);
    await tester.scrollUntilVisible(
      find.text('Door Checker'),
      200,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Door Checker'), findsOneWidget);
    expect(
      find.byKey(ValueKey('event-staff-remove-${owner['user_id']}')),
      findsNothing,
    );

    final remove = find.byKey(const ValueKey('event-staff-remove-$checkerId'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(mutations, ['add']);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(mutations, ['add', 'remove']);
    expect(find.text('Door Checker'), findsNothing);
  });

  testWidgets('check-in assignments refresh on returning to the tab', (
    tester,
  ) async {
    const eventId = '287ba5f0-41da-45f8-8b87-7d22e9983d23';
    var assigned = false;
    var assignmentRequests = 0;
    transport = MockClient((request) async {
      final isCheckinRequest =
          request.url.path.endsWith('/events/mine') &&
          request.url.queryParameters['role'] == 'checkin_staff';
      if (isCheckinRequest) assignmentRequests++;
      final payload = isCheckinRequest && assigned
          ? [
              {
                'id': eventId,
                'title': 'New door assignment',
                'status': 'published',
                'my_role': 'checkin_staff',
              },
            ]
          : [];
      return http.Response(jsonEncode(payload), 200);
    });
    ApiClient.instance = ApiClient(
      transport: transport,
      storage: _Tokens(),
      baseUrl: 'https://fixture.invalid/api/v1',
    );
    final user = CurrentUser(
      id: 'user',
      email: 'door@example.com',
      fullName: 'Door staff',
      createdAt: DateTime(2026),
      isEmailVerified: true,
      isPlatformAdmin: false,
      preferredLanguage: 'en',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Homepage(accessToken: 'legacy', currentUser: user),
      ),
    );
    await tester.pumpAndSettle();
    expect(assignmentRequests, 0);
    final navigation = find.byType(BottomNavigationBar);
    await tester.tap(
      find.descendant(of: navigation, matching: find.text('Check-in')),
    );
    await tester.pumpAndSettle();
    expect(assignmentRequests, 1);
    expect(find.text('No assigned events'), findsOneWidget);

    await tester.tap(
      find.descendant(of: navigation, matching: find.text('Profile')),
    );
    await tester.pumpAndSettle();
    assigned = true;
    await tester.tap(
      find.descendant(of: navigation, matching: find.text('Check-in')),
    );
    await tester.pumpAndSettle();
    expect(assignmentRequests, 2);
    expect(find.text('New door assignment'), findsOneWidget);
  });

  testWidgets('ticket details render the exact backend QR payload', (
    tester,
  ) async {
    const payload = 'BF1.signed-ticket-payload';
    transport = MockClient(
      (request) async => http.Response(
        jsonEncode([
          {
            'id': 'ticket-1',
            'order_id': 'order-1',
            'status': 'valid',
            'event': {
              'title': 'Real ticket show',
              'start_at': '2030-12-01T14:00:00Z',
              'venue_name': 'Arena',
              'city': 'Almaty',
            },
            'ticket_type_name': 'General',
            'attendee_name': 'Dulat',
            'attendee_email': 'dulat@example.com',
            'qr_payload': payload,
          },
        ]),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    ApiClient.instance = ApiClient(
      transport: transport,
      storage: _Tokens(),
      baseUrl: 'https://fixture.invalid/api/v1',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: TicketsTab(accessToken: 'legacy')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Real ticket show'));
    await tester.pumpAndSettle();
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.size, 220);
    expect(qr.backgroundColor, Colors.white);
    expect(find.text('ticket-1'), findsOneWidget);
  });
}

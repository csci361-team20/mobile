import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticketapp/api_client.dart';
import 'package:ticketapp/event_staff_page.dart';
import 'package:ticketapp/event_staff_service.dart';

const _eventId = '00000000-0000-4000-8000-000000000001';
const _ownerId = '00000000-0000-4000-8000-000000000002';
const _managerId = '00000000-0000-4000-8000-000000000003';
const _checkerId = '00000000-0000-4000-8000-000000000004';
const _supportId = '00000000-0000-4000-8000-000000000005';
const _addedId = '00000000-0000-4000-8000-000000000006';

Map<String, dynamic> _member(String id, String role, String name) => {
  'id': id,
  'event_id': _eventId,
  'user_id': id,
  'role': role,
  'full_name': name,
  'email': '$role@example.com',
};

class _StaffService extends EventStaffService {
  final members = [
    _member(_ownerId, 'owner', 'Event owner'),
    _member(_managerId, 'manager', 'Event manager'),
    _member(_checkerId, 'checkin_staff', 'Door checker'),
    _member(_supportId, 'support_staff', 'Support colleague'),
  ];
  int listCalls = 0;
  int addCalls = 0;
  bool failLists = false;

  @override
  Future<List<Map<String, dynamic>>> listStaff(String eventId) async {
    listCalls++;
    if (failLists) throw const ApiException(0, 'Refresh failed');
    return members.map(Map<String, dynamic>.from).toList();
  }

  @override
  Future<Map<String, dynamic>> addStaff(
    String eventId, {
    required String email,
    required String role,
  }) async {
    addCalls++;
    members.add({
      ..._member(_addedId, role, 'Confirmed server colleague'),
      'email': email,
    });
    throw const ApiException(0, 'The request outcome is unknown.');
  }

  @override
  Future<void> removeStaff(String eventId, String userId) async {
    throw StateError('No removal should be requested by this test.');
  }
}

Future<void> _open(
  WidgetTester tester,
  _StaffService service, {
  String role = 'manager',
  bool isPlatformAdmin = false,
}) async {
  tester.view.physicalSize = const Size(1000, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: EventStaffPage(
        eventId: _eventId,
        eventTitle: 'Server-managed event',
        role: role,
        isPlatformAdmin: isPlatformAdmin,
        service: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final isPlatformAdmin in [false, true]) {
    testWidgets(
      'explicit manager role restricts staff management even when platform admin is $isPlatformAdmin',
      (tester) async {
        final service = _StaffService();
        await _open(tester, service, isPlatformAdmin: isPlatformAdmin);

        expect(service.listCalls, 1);
        expect(find.text('Event owner'), findsOneWidget);
        expect(find.text('Event manager'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('event-staff-remove-$_ownerId')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('event-staff-remove-$_managerId')),
          findsNothing,
        );
        for (final userId in [_checkerId, _supportId]) {
          final remove = tester.widget<IconButton>(
            find.byKey(ValueKey('event-staff-remove-$userId')),
          );
          expect(remove.onPressed, isNotNull);
        }
        final selector = tester.widget<DropdownButton<String>>(
          find.descendant(
            of: find.byKey(const ValueKey('event-staff-role')),
            matching: find.byType(DropdownButton<String>),
          ),
        );
        expect(selector.items!.map((item) => item.value), [
          'checkin_staff',
          'support_staff',
        ]);
      },
    );
  }

  testWidgets(
    'an unknown write preserves email and blocks replay until an explicit successful refresh',
    (tester) async {
      final service = _StaffService();
      await _open(tester, service, role: 'owner');
      const email = 'new-colleague@example.com';
      final submit = find.byKey(const ValueKey('event-staff-add-submit'));
      final field = find.byKey(const ValueKey('event-staff-email'));
      final refresh = find.byKey(const ValueKey('event-staff-refresh'));
      await tester.enterText(field, email);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(service.addCalls, 1);
      expect(service.listCalls, 1);
      expect(find.text('Team member added.'), findsNothing);
      expect(find.text('Confirmed server colleague'), findsNothing);
      expect(tester.widget<TextFormField>(field).controller!.text, email);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(
        find.text(
          'The last change could not be confirmed. Refresh the team and review the saved entries before trying again.',
        ),
        findsOneWidget,
      );

      service.failLists = true;
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(service.listCalls, 2);
      expect(service.addCalls, 1);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(tester.widget<TextFormField>(field).controller!.text, email);

      service.failLists = false;
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(service.listCalls, 3);
      expect(service.addCalls, 1);
      expect(find.text('Confirmed server colleague'), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(tester.widget<TextFormField>(field).controller!.text, email);
      expect(find.text('Team member added.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

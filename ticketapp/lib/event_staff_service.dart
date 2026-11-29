import 'api_client.dart';

class EventStaffService {
  static const assignableRoles = ['manager', 'checkin_staff', 'support_staff'];
  static const roles = ['owner', ...assignableRoles];

  final ApiClient client;

  EventStaffService({ApiClient? client})
    : client = client ?? ApiClient.instance;

  bool _isId(dynamic value) =>
      value is String &&
      RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(value);

  String _id(String value) {
    if (!_isId(value)) {
      throw const ApiException(400, 'Choose a valid event or team member.');
    }
    return value.toLowerCase();
  }

  Map<String, dynamic> _member(dynamic value, String eventId) {
    if (value is! Map<String, dynamic> ||
        !_isId(value['id']) ||
        !_isId(value['event_id']) ||
        !_isId(value['user_id']) ||
        (value['event_id'] as String).toLowerCase() != eventId ||
        !roles.contains(value['role']) ||
        value['full_name'] is! String ||
        value['email'] is! String) {
      throw const ApiException(
        502,
        'The server returned an invalid team member.',
      );
    }
    return {
      'id': (value['id'] as String).toLowerCase(),
      'event_id': (value['event_id'] as String).toLowerCase(),
      'user_id': (value['user_id'] as String).toLowerCase(),
      'role': value['role'],
      'full_name': value['full_name'],
      'email': value['email'],
    };
  }

  Future<List<Map<String, dynamic>>> listStaff(String eventId) async {
    final event = _id(eventId);
    final value = await client.get('/events/$event/staff');
    if (value is! List) {
      throw const ApiException(
        502,
        'The server returned an invalid team list.',
      );
    }
    return value.map((member) => _member(member, event)).toList();
  }

  Future<Map<String, dynamic>> addStaff(
    String eventId, {
    required String email,
    required String role,
  }) async {
    final event = _id(eventId);
    final address = email.trim();
    if (address.length > 255 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      throw const ApiException(400, 'Enter the email of a BiletFlow account.');
    }
    if (!assignableRoles.contains(role)) {
      throw const ApiException(400, 'Choose an assignable event staff role.');
    }
    return _member(
      await client.post(
        '/events/$event/staff',
        body: {'email': address, 'role': role},
      ),
      event,
    );
  }

  Future<void> removeStaff(String eventId, String userId) async {
    final event = _id(eventId);
    final user = _id(userId);
    final response = await client.delete('/events/$event/staff/$user');
    if (response != null) {
      throw const ApiException(
        502,
        'Removal could not be confirmed. Refresh the event team before retrying.',
      );
    }
  }
}

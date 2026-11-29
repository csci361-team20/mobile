import 'dart:async';

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'event_staff_labels.dart';
import 'event_staff_service.dart';

class EventStaffPage extends StatefulWidget {
  final String eventId;
  final String eventTitle;
  final String? role;
  final bool isPlatformAdmin;
  final EventStaffService? service;

  const EventStaffPage({
    super.key,
    required this.eventId,
    required this.eventTitle,
    this.role,
    this.isPlatformAdmin = false,
    this.service,
  });

  @override
  State<EventStaffPage> createState() => _EventStaffPageState();
}

class _EventStaffPageState extends State<EventStaffPage> {
  late final EventStaffService _service = widget.service ?? EventStaffService();
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  List<Map<String, dynamic>> _members = [];
  String _selectedRole = 'checkin_staff';
  bool _loading = true;
  bool _loaded = false;
  bool _busy = false;
  bool _confirming = false;
  bool _uncertain = false;
  Object? _failure;
  String? _notice;
  int _request = 0;

  bool get _managerRestricted => widget.role == 'manager';
  bool get _canAccess =>
      ['owner', 'manager'].contains(widget.role) || widget.isPlatformAdmin;
  bool get _canMutate =>
      _canAccess &&
      _loaded &&
      !_loading &&
      !_busy &&
      !_confirming &&
      !_uncertain;
  List<String> get _availableRoles => [
    'checkin_staff',
    'support_staff',
    if (!_managerRestricted) 'manager',
  ];

  @override
  void initState() {
    super.initState();
    if (_canAccess) {
      unawaited(_load());
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  String _label(String source, [Map<String, Object?> values = const {}]) =>
      staffLabel(context, source, values);

  String _roleLabel(String role) => _label(switch (role) {
    'owner' => 'Owner',
    'manager' => 'Manager',
    'checkin_staff' => 'QR checker',
    'support_staff' => 'Support staff',
    _ => role,
  });

  String _errorMessage(Object error, {bool loading = false}) => _label(
    error is ApiException
        ? error.message
        : loading
        ? 'Could not load the event team.'
        : 'Could not update the event team.',
  );

  bool _canRemove(Map<String, dynamic> member) =>
      _canMutate &&
      member['role'] != 'owner' &&
      (!_managerRestricted ||
          ['checkin_staff', 'support_staff'].contains(member['role']));

  Future<void> _load() async {
    if (!_canAccess || _busy || _confirming || (_loading && _request > 0)) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _failure = null;
      _notice = null;
    });
    try {
      final members = await _service.listStaff(widget.eventId);
      if (!mounted || request != _request) return;
      setState(() {
        _members = members;
        _loaded = true;
        _uncertain = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _failure = error;
        _loaded = false;
        if (error is ApiException &&
            [401, 403, 404].contains(error.statusCode)) {
          _members = [];
        }
      });
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  void _mutationFailed(Object error) {
    _failure = error;
    if (error is! ApiException ||
        error.statusCode == 0 ||
        error.statusCode >= 500) {
      _uncertain = true;
    }
    if (error is ApiException && [401, 403].contains(error.statusCode)) {
      _members = [];
      _loaded = false;
    }
  }

  Future<void> _add() async {
    if (!_canMutate || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failure = null;
      _notice = null;
    });
    try {
      final member = await _service.addStaff(
        widget.eventId,
        email: _email.text.trim(),
        role: _selectedRole,
      );
      if (!mounted) return;
      setState(() {
        _members = [
          ..._members.where((item) => item['user_id'] != member['user_id']),
          member,
        ];
        _notice = 'Team member added.';
        _email.clear();
      });
    } catch (error) {
      if (mounted) setState(() => _mutationFailed(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Map<String, dynamic> member) async {
    if (!_canRemove(member)) return;
    setState(() => _confirming = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_label('Remove team member')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _label('Remove {name} from this event?', {
                'name': member['full_name'],
              }),
            ),
            const SizedBox(height: 12),
            Text(_label('Their staff access to this event will be removed.')),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('event-staff-remove-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_label('Cancel')),
          ),
          FilledButton(
            key: const ValueKey('event-staff-remove-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_label('Remove')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _confirming = false);
    if (confirmed != true || !_canRemove(member)) return;
    setState(() {
      _busy = true;
      _failure = null;
      _notice = null;
    });
    try {
      await _service.removeStaff(widget.eventId, '${member['user_id']}');
      if (!mounted) return;
      setState(() {
        _members = _members
            .where((item) => item['user_id'] != member['user_id'])
            .toList();
        _notice = 'Team member removed.';
      });
    } catch (error) {
      if (mounted) setState(() => _mutationFailed(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _message(String text, {bool error = false}) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: error ? colors.errorContainer : colors.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: error
                ? colors.onErrorContainer
                : colors.onSecondaryContainer,
          ),
        ),
      ),
    );
  }

  Widget _memberCard(Map<String, dynamic> member) {
    final role = '${member['role']}';
    final locked = role == 'owner' || (_managerRestricted && role == 'manager');
    return Card(
      key: ValueKey('event-staff-member-${member['user_id']}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 12),
              child: Icon(switch (role) {
                'owner' => Icons.workspace_premium_outlined,
                'manager' => Icons.manage_accounts_outlined,
                'support_staff' => Icons.support_agent_outlined,
                _ => Icons.qr_code_scanner,
              }),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${member['full_name']}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text('${member['email']}'),
                  const SizedBox(height: 8),
                  Text(
                    _roleLabel(role),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (locked)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Tooltip(
                  message: _label(
                    role == 'owner' ? 'The event owner cannot be removed.' : 'Only the owner or an administrator can remove a manager.',
                  ),
                  child: const Icon(Icons.lock_outline, size: 20),
                ),
              )
            else
              IconButton(
                key: ValueKey('event-staff-remove-${member['user_id']}'),
                tooltip: _label('Remove team member'),
                onPressed: _canRemove(member) ? () => _remove(member) : null,
                icon: const Icon(Icons.person_remove_outlined),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_label('Event team')),
          actions: [
            if (_canAccess)
              IconButton(
                key: const ValueKey('event-staff-refresh'),
                tooltip: _label('Refresh'),
                onPressed: _loading || _busy ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
        body: !_canAccess
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _label(
                      'Only event owners, managers, and platform administrators can view this team.',
                    ),
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      widget.eventTitle,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    if (_loading || _busy) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: 16),
                    ],
                    if (_failure != null)
                      _message(
                        _errorMessage(_failure!, loading: !_loaded),
                        error: true,
                      ),
                    if (_notice != null) _message(_label(_notice!)),
                    if (_uncertain) ...[
                      _message(
                        _label(
                          'The last change could not be confirmed. Refresh the team and review the saved entries before trying again.',
                        ),
                        error: true,
                      ),
                      OutlinedButton.icon(
                        onPressed: _loading || _busy ? null : _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(_label('Refresh team')),
                      ),
                    ] else if (!_loaded && !_loading && _failure != null)
                      OutlinedButton(
                        key: const ValueKey('event-staff-retry'),
                        onPressed: _busy ? null : _load,
                        child: Text(_label('Try again')),
                      ),
                    if (!_loaded && _members.isNotEmpty)
                      _message(
                        _label(
                          'Showing previously loaded entries. Refresh the team before making changes.',
                        ),
                      ),
                    const SizedBox(height: 8),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _label('Add team member'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _label(
                                  'Add an existing BiletFlow account by email.',
                                ),
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                key: const ValueKey('event-staff-email'),
                                controller: _email,
                                enabled: _canMutate,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                autocorrect: false,
                                enableSuggestions: false,
                                autofillHints: const [AutofillHints.email],
                                maxLength: 255,
                                decoration: InputDecoration(
                                  labelText: _label('Email address'),
                                  border: const OutlineInputBorder(),
                                ),
                                validator: (value) =>
                                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                        .hasMatch((value ?? '').trim())
                                    ? null
                                    : _label('Enter a valid email address.'),
                                onFieldSubmitted: (_) => _add(),
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                key: const ValueKey('event-staff-role'),
                                initialValue: _selectedRole,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: _label('Event role'),
                                  border: const OutlineInputBorder(),
                                ),
                                items: _availableRoles
                                    .map(
                                      (role) => DropdownMenuItem(
                                        value: role,
                                        child: Text(_roleLabel(role)),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _canMutate
                                    ? (value) {
                                        if (value != null) {
                                          setState(() => _selectedRole = value);
                                        }
                                      }
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _label(
                                  'QR checkers scan and check in tickets for this event.',
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (_managerRestricted) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _label(
                                    'Managers can manage QR checkers and support staff. Only owners or platform administrators can manage managers.',
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                key: const ValueKey('event-staff-add-submit'),
                                onPressed: _canMutate ? _add : null,
                                icon: const Icon(Icons.person_add_outlined),
                                label: Text(_label('Add team member')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    Text(
                      _label('Your team'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (_loaded && !_loading && _members.isEmpty)
                      _message(_label('No team members were returned.')),
                    ..._members.map(_memberCard),
                  ],
                ),
              ),
      ),
    );
  }
}

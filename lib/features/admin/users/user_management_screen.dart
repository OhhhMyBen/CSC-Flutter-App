import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../models/user_model.dart';
import '../../../services/firebase_database_service.dart';

/// Admin user management screen for monitoring, activating, deactivating, and banning user accounts.
class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  bool _loading = true;
  List<UserModel> _users = [];
  String _searchQuery = '';
  AccountStatus? _statusFilter;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _loading = true);
    try {
      final db = context.read<FirebaseDatabaseService>();
      final usersMap = await db.getMap(FirebasePaths.users);
      final List<UserModel> list = [];

      if (usersMap != null) {
        usersMap.forEach((uid, val) {
          final map = toStringMap(val);
          list.add(UserModel.fromMap(map, id: uid));
        });
      }

      setState(() {
        _users = list;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _updateUserStatus(UserModel user, AccountStatus newStatus) async {
    try {
      final db = context.read<FirebaseDatabaseService>();
      await db.set('${FirebasePaths.user(user.id)}/status', newStatus.value);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Updated ${user.username} status to ${newStatus.label}'),
            backgroundColor: Colors.green,
          ),
        );
        _loadUsers();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  List<UserModel> get _filteredUsers {
    return _users.where((u) {
      if (_statusFilter != null && u.status != _statusFilter) return false;
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        return u.username.toLowerCase().contains(query) ||
            u.email.toLowerCase().contains(query) ||
            u.fullName.toLowerCase().contains(query);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;

    return Scaffold(
      appBar: AppBar(
        title: const Text('User Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadUsers,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search user by name, username, or email...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('All Statuses'),
                          selected: _statusFilter == null,
                          onSelected: (_) => setState(() => _statusFilter = null),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        FilterChip(
                          label: const Text('Active'),
                          selected: _statusFilter == AccountStatus.active,
                          onSelected: (_) => setState(() => _statusFilter = AccountStatus.active),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        FilterChip(
                          label: const Text('Inactive'),
                          selected: _statusFilter == AccountStatus.inactive,
                          onSelected: (_) => setState(() => _statusFilter = AccountStatus.inactive),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        FilterChip(
                          label: const Text('Banned'),
                          selected: _statusFilter == AccountStatus.banned,
                          onSelected: (_) => setState(() => _statusFilter = AccountStatus.banned),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? const Center(child: Text('No users matching criteria.'))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final user = filtered[index];
                            Color statusColor = Colors.green;
                            if (user.status == AccountStatus.inactive) statusColor = Colors.orange;
                            if (user.status == AccountStatus.banned) statusColor = Colors.red;

                            return Card(
                              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: user.isAdmin ? Colors.purple.shade100 : Colors.blue.shade100,
                                  child: Icon(
                                    user.isAdmin ? Icons.admin_panel_settings : Icons.person,
                                    color: user.isAdmin ? Colors.purple : Colors.blue,
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(width: AppSpacing.xs),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(user.status.label),
                                      backgroundColor: statusColor.withValues(alpha: 0.15),
                                      labelStyle: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                subtitle: Text(
                                  'Username: ${user.username} • ${user.email}\nKey: ${user.registrationCode.isNotEmpty ? user.registrationCode : 'Legacy'}',
                                ),
                                trailing: PopupMenuButton<AccountStatus>(
                                  icon: const Icon(Icons.more_vert),
                                  onSelected: (status) => _updateUserStatus(user, status),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: AccountStatus.active,
                                      child: Row(children: [Icon(Icons.check_circle, color: Colors.green), SizedBox(width: 8), Text('Activate')]),
                                    ),
                                    PopupMenuItem(
                                      value: AccountStatus.inactive,
                                      child: Row(children: [Icon(Icons.pause_circle, color: Colors.orange), SizedBox(width: 8), Text('Deactivate')]),
                                    ),
                                    PopupMenuItem(
                                      value: AccountStatus.banned,
                                      child: Row(children: [Icon(Icons.block, color: Colors.red), SizedBox(width: 8), Text('Ban User')]),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

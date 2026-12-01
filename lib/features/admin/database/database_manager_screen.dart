import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../services/firebase_database_service.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/loading_widget.dart';

enum _ValueKind { string, number, boolean, json }

class _RootCollection {
  const _RootCollection({
    required this.path,
    required this.label,
    required this.description,
    required this.icon,
    required this.isTransient,
  });

  final String path;
  final String label;
  final String description;
  final IconData icon;
  final bool isTransient;
}

/// File-manager-style CRUD explorer and cleanup tool for Firebase Realtime Database.
class DatabaseManagerScreen extends StatefulWidget {
  const DatabaseManagerScreen({super.key});

  @override
  State<DatabaseManagerScreen> createState() => _DatabaseManagerScreenState();
}

class _DatabaseManagerScreenState extends State<DatabaseManagerScreen> {
  static const List<_RootCollection> _rootCollections = [
    _RootCollection(
      path: FirebasePaths.history,
      label: 'Exam & Practice History',
      description: 'Saved session history per user',
      icon: Icons.history,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.examResults,
      label: 'Exam Results',
      description: 'Completed mock exam result records',
      icon: Icons.fact_check_outlined,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.userProgress,
      label: 'User Progress',
      description: 'Per-user accuracy and completed question stats',
      icon: Icons.trending_up,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.weakTopics,
      label: 'Weak Topics',
      description: 'Missed questions tracked for spaced repetition',
      icon: Icons.psychology_outlined,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.reviewSchedules,
      label: 'Review Schedules',
      description: 'Spaced repetition review timestamps',
      icon: Icons.event_repeat_outlined,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.questionReports,
      label: 'Question Reports',
      description: 'Issue reports submitted by students',
      icon: Icons.report_problem_outlined,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.leaderboard,
      label: 'Leaderboard',
      description: 'Public student ranking entries',
      icon: Icons.leaderboard_outlined,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.auditLogs,
      label: 'Audit Logs',
      description: 'Admin and system activity logs',
      icon: Icons.receipt_long_outlined,
      isTransient: true,
    ),
    _RootCollection(
      path: FirebasePaths.questions,
      label: 'Questions',
      description: 'Question bank grouped by category',
      icon: Icons.quiz_outlined,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.categories,
      label: 'Categories',
      description: 'Subject categories metadata',
      icon: Icons.category_outlined,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.users,
      label: 'Users',
      description: 'Registered user profiles and roles',
      icon: Icons.people_outline,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.usernames,
      label: 'Usernames Index',
      description: 'Username-to-email lookup index',
      icon: Icons.alternate_email,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.emails,
      label: 'Emails Index',
      description: 'Encoded email lookup index',
      icon: Icons.email_outlined,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.registrationCodes,
      label: 'Registration Codes',
      description: '20-character registration codes',
      icon: Icons.vpn_key_outlined,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.activationKeys,
      label: 'Activation Keys',
      description: 'Legacy activation key records',
      icon: Icons.key_outlined,
      isTransient: false,
    ),
    _RootCollection(
      path: FirebasePaths.appSettings,
      label: 'App Settings',
      description: 'Global application configuration',
      icon: Icons.settings_outlined,
      isTransient: false,
    ),
  ];

  final List<String> _segments = [];
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedKeys = {};

  Object? _currentValue;
  bool _isLoading = false;
  bool _selectionMode = false;
  String? _errorMessage;
  String _searchQuery = '';

  String get _currentPath => _segments.join('/');
  bool get _isAtRoot => _segments.isEmpty;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentNode() async {
    if (_isAtRoot) {
      setState(() {
        _currentValue = null;
        _errorMessage = null;
        _isLoading = false;
        _selectedKeys.clear();
        _selectionMode = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedKeys.clear();
      _selectionMode = false;
    });

    try {
      final db = context.read<FirebaseDatabaseService>();
      final value = await db.getValue(_currentPath);
      if (!mounted) return;
      setState(() {
        _currentValue = value;
        _isLoading = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load "$_currentPath".';
        _isLoading = false;
      });
    }
  }

  void _openFolder(String key) {
    _segments.add(key);
    _searchController.clear();
    _searchQuery = '';
    _loadCurrentNode();
  }

  void _navigateToDepth(int depth) {
    if (depth < 0) {
      _segments.clear();
    } else if (depth < _segments.length) {
      _segments.removeRange(depth, _segments.length);
    }
    _searchController.clear();
    _searchQuery = '';
    _loadCurrentNode();
  }

  String _childPath(String key) =>
      _currentPath.isEmpty ? key : '$_currentPath/$key';

  List<MapEntry<String, Object?>> _currentEntries() {
    final val = _currentValue;
    List<MapEntry<String, Object?>> entries;
    if (val is Map<String, dynamic>) {
      entries = val.entries.toList()
        ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    } else if (val is List) {
      entries = [
        for (int i = 0; i < val.length; i++) MapEntry('$i', val[i]),
      ];
    } else {
      entries = const [];
    }

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return entries;
    return entries.where((e) {
      if (e.key.toLowerCase().contains(query)) return true;
      return _previewValue(e.value).toLowerCase().contains(query);
    }).toList();
  }

  bool _isContainer(Object? value) => value is Map || value is List;

  String _previewValue(Object? value) {
    if (value == null) return 'null';
    if (value is Map) return '${value.length} items';
    if (value is List) return '${value.length} items';
    final text = value.toString();
    return text.length > 80 ? '${text.substring(0, 80)}...' : text;
  }

  String _typeLabel(Object? value) {
    if (value == null) return 'null';
    if (value is Map) return 'Folder';
    if (value is List) return 'List';
    if (value is bool) return 'bool';
    if (value is num) return 'num';
    return 'string';
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    String confirmLabel = 'Delete',
    bool destructive = true,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    foregroundColor: Theme.of(ctx).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _clearAllTransientData() async {
    final transient = _rootCollections.where((c) => c.isTransient).toList();
    final names = transient.map((c) => '• ${c.label} (/${c.path})').join('\n');
    final confirmed = await _confirmAction(
      title: 'Clear Activity & History Data?',
      message:
          'This will permanently delete all records in:\n\n$names\n\n'
          'Core data (users, questions, categories, codes, settings) will NOT be affected.',
      confirmLabel: 'Clear All',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isLoading = true);
    try {
      final db = context.read<FirebaseDatabaseService>();
      final updates = <String, Object?>{
        for (final item in transient) item.path: null,
      };
      await db.update(updates);
      _showSnack('Cleared ${transient.length} activity collections.');
    } on AppException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Failed to clear activity data.', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteNode(String path, String displayName) async {
    final confirmed = await _confirmAction(
      title: 'Delete "$displayName"?',
      message: 'This will permanently remove /$path and any nested data.',
    );
    if (!confirmed || !mounted) return;

    try {
      await context.read<FirebaseDatabaseService>().remove(path);
      _showSnack('Deleted /$path');
      await _loadCurrentNode();
    } on AppException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Failed to delete /$path.', isError: true);
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedKeys.isEmpty) return;
    final count = _selectedKeys.length;
    final confirmed = await _confirmAction(
      title: 'Delete $count Selected Item${count == 1 ? '' : 's'}?',
      message:
          'This will permanently delete $count item${count == 1 ? '' : 's'} under /$_currentPath.',
      confirmLabel: 'Delete ($count)',
    );
    if (!confirmed || !mounted) return;

    try {
      final db = context.read<FirebaseDatabaseService>();
      if (_currentValue is List) {
        final list = List<Object?>.from(_currentValue as List);
        final indices = _selectedKeys
            .map(int.tryParse)
            .whereType<int>()
            .toList()
          ..sort((a, b) => b.compareTo(a));
        for (final idx in indices) {
          if (idx >= 0 && idx < list.length) {
            list.removeAt(idx);
          }
        }
        await db.set(_currentPath, list.isEmpty ? null : list);
      } else {
        final updates = <String, Object?>{
          for (final key in _selectedKeys) _childPath(key): null,
        };
        await db.update(updates);
      }
      _showSnack('Deleted $count item${count == 1 ? '' : 's'}.');
      await _loadCurrentNode();
    } on AppException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Failed to delete selected items.', isError: true);
    }
  }

  Future<void> _showCreateEntryDialog() async {
    final isList = _currentValue is List;
    final db = context.read<FirebaseDatabaseService>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EntryEditorDialog(
        title: 'Add Entry in /${_currentPath.isEmpty ? 'root' : _currentPath}',
        subtitle: null,
        showKeyField: !isList,
        confirmLabel: 'Save',
        initialKind: _ValueKind.string,
        initialText: '',
        initialBool: true,
        onSave: (key, value) async {
          if (isList) {
            final list = List<Object?>.from(_currentValue as List)..add(value);
            await db.set(_currentPath, list);
          } else {
            await db.set(_childPath(key), value);
          }
        },
      ),
    );

    if (saved == true) {
      _showSnack('Entry saved.');
      await _loadCurrentNode();
    }
  }

  Future<void> _showEditDialog(String path, String key, Object? currentValue) async {
    final db = context.read<FirebaseDatabaseService>();
    final isJson = _isContainer(currentValue);
    final initialText = isJson
        ? const JsonEncoder.withIndent('  ').convert(currentValue)
        : (currentValue?.toString() ?? '');
    final initialKind = currentValue is bool
        ? _ValueKind.boolean
        : currentValue is num
            ? _ValueKind.number
            : isJson
                ? _ValueKind.json
                : _ValueKind.string;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EntryEditorDialog(
        title: 'Edit "$key"',
        subtitle: '/$path',
        showKeyField: false,
        confirmLabel: 'Update',
        initialKind: initialKind,
        initialText: initialText,
        initialBool: currentValue is bool ? currentValue : false,
        onSave: (_, value) => db.set(path, value),
      ),
    );

    if (saved == true) {
      _showSnack('Updated /$path');
      await _loadCurrentNode();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = _currentEntries();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Database File Manager'),
        actions: [
          if (!_isAtRoot && entries.isNotEmpty)
            IconButton(
              tooltip: _selectionMode ? 'Cancel selection' : 'Select multiple',
              icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
              onPressed: () => setState(() {
                _selectionMode = !_selectionMode;
                if (!_selectionMode) _selectedKeys.clear();
              }),
            ),
          if (!_isAtRoot)
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: _loadCurrentNode,
            ),
        ],
      ),
      floatingActionButton: _isAtRoot
          ? null
          : _selectionMode && _selectedKeys.isNotEmpty
              ? FloatingActionButton.extended(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                  icon: const Icon(Icons.delete_outline),
                  label: Text('Delete (${_selectedKeys.length})'),
                  onPressed: _deleteSelected,
                )
              : FloatingActionButton.extended(
                  icon: const Icon(Icons.add),
                  label: const Text('Add Entry'),
                  onPressed: _showCreateEntryDialog,
                ),
      body: SafeArea(
        child: Column(
          children: [
            // Breadcrumb bar
            Material(
              color: theme.colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    if (!_isAtRoot)
                      IconButton(
                        tooltip: 'Up one folder',
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: () => _navigateToDepth(_segments.length - 1),
                      ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.storage, size: 16),
                              label: const Text('Root'),
                              onPressed: _isAtRoot
                                  ? null
                                  : () => _navigateToDepth(-1),
                            ),
                            for (int i = 0; i < _segments.length; i++) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(Icons.chevron_right, size: 18),
                              ),
                              ActionChip(
                                label: Text(_segments[i]),
                                onPressed: i == _segments.length - 1
                                    ? null
                                    : () => _navigateToDepth(i + 1),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (!_isAtRoot && _currentValue != null) ...[
                      IconButton(
                        tooltip: 'Edit folder JSON',
                        icon: const Icon(Icons.data_object),
                        onPressed: () => _showEditDialog(
                          _currentPath,
                          _segments.last,
                          _currentValue,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Clear this folder',
                        icon: Icon(
                          Icons.delete_sweep_outlined,
                          color: theme.colorScheme.error,
                        ),
                        onPressed: () =>
                            _deleteNode(_currentPath, _segments.last),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (!_isAtRoot)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Filter keys or values...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),

            Expanded(
              child: _buildBody(theme, entries),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme, List<MapEntry<String, Object?>> entries) {
    if (_isLoading) {
      return const LoadingWidget(message: 'Loading database...');
    }
    if (_errorMessage != null) {
      return ErrorState(
        message: _errorMessage!,
        onRetry: _loadCurrentNode,
      );
    }

    if (_isAtRoot) {
      final transient = _rootCollections.where((c) => c.isTransient).toList();
      final core = _rootCollections.where((c) => !c.isTransient).toList();

      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            color: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.cleaning_services_outlined,
                          color: theme.colorScheme.error),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Quick Database Cleanup',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Clear exam history, results, weak topics, reports, and logs without touching questions, categories, or user accounts.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.error,
                          foregroundColor: theme.colorScheme.onError,
                        ),
                        icon: const Icon(Icons.delete_sweep),
                        label: const Text('Clear All Activity Data'),
                        onPressed: _clearAllTransientData,
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.history),
                        label: const Text('Clear History Only'),
                        onPressed: () =>
                            _deleteNode(FirebasePaths.history, 'Exam History'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Activity & Transient Collections',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.hintColor,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...transient.map((c) => _buildRootTile(theme, c)),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Core Collections',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.hintColor,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...core.map((c) => _buildRootTile(theme, c)),
        ],
      );
    }

    if (_currentValue == null) {
      return EmptyState(
        icon: Icons.folder_open,
        message: 'No data at /$_currentPath.',
        action: FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add Entry'),
          onPressed: _showCreateEntryDialog,
        ),
      );
    }

    if (!_isContainer(_currentValue)) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(_segments.last),
            subtitle: Text('${_typeLabel(_currentValue)}: $_currentValue'),
            trailing: IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () =>
                  _showEditDialog(_currentPath, _segments.last, _currentValue),
            ),
          ),
        ),
      );
    }

    if (entries.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off,
        message: 'No matching entries in this folder.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final key = entry.key;
        final value = entry.value;
        final isFolder = _isContainer(value);
        final path = _childPath(key);
        final isSelected = _selectedKeys.contains(key);

        return Card(
          child: ListTile(
            leading: _selectionMode
                ? Checkbox(
                    value: isSelected,
                    onChanged: (checked) => setState(() {
                      if (checked == true) {
                        _selectedKeys.add(key);
                      } else {
                        _selectedKeys.remove(key);
                      }
                    }),
                  )
                : CircleAvatar(
                    backgroundColor: isFolder
                        ? Colors.amber.withValues(alpha: 0.18)
                        : theme.colorScheme.primaryContainer,
                    child: Icon(
                      isFolder ? Icons.folder : Icons.description_outlined,
                      color: isFolder
                          ? Colors.amber.shade800
                          : theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
            title: Text(
              key,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${_typeLabel(value)} • ${_previewValue(value)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: _selectionMode
                ? () => setState(() {
                      if (isSelected) {
                        _selectedKeys.remove(key);
                      } else {
                        _selectedKeys.add(key);
                      }
                    })
                : isFolder
                    ? () => _openFolder(key)
                    : () => _showEditDialog(path, key, value),
            trailing: _selectionMode
                ? null
                : PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'open') {
                        _openFolder(key);
                      } else if (action == 'edit') {
                        _showEditDialog(path, key, value);
                      } else if (action == 'delete') {
                        _deleteNode(path, key);
                      }
                    },
                    itemBuilder: (_) => [
                      if (isFolder)
                        const PopupMenuItem(
                          value: 'open',
                          child: ListTile(
                            leading: Icon(Icons.folder_open),
                            title: Text('Open Folder'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: Text(isFolder ? 'Edit JSON' : 'Edit Value'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(
                            Icons.delete_outline,
                            color: theme.colorScheme.error,
                          ),
                          title: Text(
                            'Delete',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildRootTile(ThemeData theme, _RootCollection collection) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: collection.isTransient
                ? Colors.orange.withValues(alpha: 0.15)
                : theme.colorScheme.primaryContainer,
            child: Icon(
              collection.icon,
              color: collection.isTransient
                  ? Colors.orange.shade800
                  : theme.colorScheme.onPrimaryContainer,
            ),
          ),
          title: Text(
            collection.label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text('/${collection.path} • ${collection.description}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Clear /${collection.path}',
                icon: Icon(
                  Icons.delete_outline,
                  color: theme.colorScheme.error,
                ),
                onPressed: () =>
                    _deleteNode(collection.path, collection.label),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          onTap: () => _openFolder(collection.path),
        ),
      ),
    );
  }
}

class _EntryEditorDialog extends StatefulWidget {
  const _EntryEditorDialog({
    required this.title,
    required this.subtitle,
    required this.showKeyField,
    required this.confirmLabel,
    required this.initialKind,
    required this.initialText,
    required this.initialBool,
    required this.onSave,
  });

  final String title;
  final String? subtitle;
  final bool showKeyField;
  final String confirmLabel;
  final _ValueKind initialKind;
  final String initialText;
  final bool initialBool;
  final Future<void> Function(String key, Object? value) onSave;

  @override
  State<_EntryEditorDialog> createState() => _EntryEditorDialogState();
}

class _EntryEditorDialogState extends State<_EntryEditorDialog> {
  late final TextEditingController _keyController;
  late final TextEditingController _valueController;
  late _ValueKind _selectedKind;
  late bool _boolValue;
  String? _formError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _keyController = TextEditingController();
    _valueController = TextEditingController(text: widget.initialText);
    _selectedKind = widget.initialKind;
    _boolValue = widget.initialBool;
  }

  @override
  void dispose() {
    _keyController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final key = _keyController.text.trim();
    if (widget.showKeyField) {
      if (key.isEmpty) {
        setState(() => _formError = 'Key name is required.');
        return;
      }
      if (RegExp(r'[.#$\[\]/]').hasMatch(key)) {
        setState(() => _formError = 'Key cannot contain . # \$ [ ] or /');
        return;
      }
    }

    Object? parsedValue;
    final rawText = _valueController.text;
    switch (_selectedKind) {
      case _ValueKind.string:
        parsedValue = rawText;
      case _ValueKind.number:
        final numVal = num.tryParse(rawText.trim());
        if (numVal == null) {
          setState(() => _formError = 'Enter a valid number.');
          return;
        }
        parsedValue = numVal;
      case _ValueKind.boolean:
        parsedValue = _boolValue;
      case _ValueKind.json:
        try {
          parsedValue = jsonDecode(rawText);
        } catch (_) {
          setState(() => _formError = 'Invalid JSON syntax.');
          return;
        }
    }

    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      await widget.onSave(key, parsedValue);
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) setState(() => _formError = e.message);
    } catch (_) {
      if (mounted) setState(() => _formError = 'Failed to save entry.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.subtitle != null) ...[
                Text(
                  widget.subtitle!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (widget.showKeyField) ...[
                TextField(
                  controller: _keyController,
                  decoration: const InputDecoration(
                    labelText: 'Key Name',
                    hintText: 'e.g. item_01',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              DropdownButtonFormField<_ValueKind>(
                initialValue: _selectedKind,
                decoration: const InputDecoration(
                  labelText: 'Value Type',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: _ValueKind.string,
                    child: Text('String'),
                  ),
                  DropdownMenuItem(
                    value: _ValueKind.number,
                    child: Text('Number'),
                  ),
                  DropdownMenuItem(
                    value: _ValueKind.boolean,
                    child: Text('Boolean'),
                  ),
                  DropdownMenuItem(
                    value: _ValueKind.json,
                    child: Text('JSON (Object / Array)'),
                  ),
                ],
                onChanged: (val) {
                  if (val == null) return;
                  setState(() {
                    _selectedKind = val;
                    _formError = null;
                  });
                },
              ),
              const SizedBox(height: AppSpacing.md),
              if (_selectedKind == _ValueKind.boolean)
                SwitchListTile(
                  title: const Text('Value'),
                  subtitle: Text(_boolValue ? 'true' : 'false'),
                  value: _boolValue,
                  onChanged: (val) => setState(() => _boolValue = val),
                )
              else
                TextField(
                  controller: _valueController,
                  maxLines: _selectedKind == _ValueKind.json ? 10 : 3,
                  keyboardType: _selectedKind == _ValueKind.number
                      ? const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        )
                      : TextInputType.multiline,
                  style: _selectedKind == _ValueKind.json
                      ? const TextStyle(fontFamily: 'monospace', fontSize: 12)
                      : null,
                  decoration: InputDecoration(
                    labelText: _selectedKind == _ValueKind.json
                        ? 'JSON Value'
                        : 'Value',
                    hintText: _selectedKind == _ValueKind.json
                        ? '{"key": "value"}'
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
              if (_formError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _formError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

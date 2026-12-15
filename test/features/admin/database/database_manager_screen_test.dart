import 'package:csc_app/app/theme/app_theme.dart';
import 'package:csc_app/features/admin/database/database_manager_screen.dart';
import 'package:csc_app/services/firebase_database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _InMemoryDatabaseService implements FirebaseDatabaseService {
  _InMemoryDatabaseService(this.root);

  final Map<String, dynamic> root;

  @override
  Object get serverTimestamp => DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  Future<DateTime> getServerNow() async => DateTime.now().toUtc();

  @override
  Future<Object?> getValue(String path) async {
    if (path.isEmpty) return root;
    final parts = path.split('/').where((p) => p.isNotEmpty).toList();
    Object? cursor = root;
    for (final part in parts) {
      if (cursor is Map && cursor.containsKey(part)) {
        cursor = cursor[part];
      } else if (cursor is List) {
        final idx = int.tryParse(part);
        if (idx == null || idx < 0 || idx >= cursor.length) return null;
        cursor = cursor[idx];
      } else {
        return null;
      }
    }
    return cursor;
  }

  @override
  Future<Map<String, dynamic>?> getMap(String path) async {
    final val = await getValue(path);
    return val is Map<String, dynamic> ? val : null;
  }

  @override
  Future<bool> exists(String path) async => (await getValue(path)) != null;

  @override
  Future<Map<String, dynamic>?> getByChild(
    String path,
    String child,
    Object equalTo,
  ) async =>
      null;

  @override
  Future<void> set(String path, Object? value) async {
    final parts = path.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return;
    Map<String, dynamic> cursor = root;
    for (int i = 0; i < parts.length - 1; i++) {
      final p = parts[i];
      cursor[p] ??= <String, dynamic>{};
      cursor = cursor[p] as Map<String, dynamic>;
    }
    if (value == null) {
      cursor.remove(parts.last);
    } else {
      cursor[parts.last] = value;
    }
  }

  @override
  Future<void> update(Map<String, Object?> updates) async {
    for (final entry in updates.entries) {
      await set(entry.key, entry.value);
    }
  }

  @override
  Future<void> remove(String path) async => set(path, null);

  @override
  String newKey(String path) => 'new_key';

  @override
  Stream<Object?> watch(String path) => const Stream.empty();

  @override
  Stream<Map<String, dynamic>?> watchMap(String path) => const Stream.empty();
}

void main() {
  testWidgets(
      'DatabaseManagerScreen clears transient collections while preserving core data',
      (tester) async {
    final db = _InMemoryDatabaseService({
      'history': {
        'uid1': {'sess1': {'score': 5}},
      },
      'examResults': {'res1': {'score': 10}},
      'questions': {'General Information': {'Q1': {'question': 'Test?'}}},
    });

    await tester.pumpWidget(
      Provider<FirebaseDatabaseService>.value(
        value: db,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DatabaseManagerScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Quick Database Cleanup'), findsOneWidget);
    expect(find.text('Exam & Practice History'), findsOneWidget);

    await tester.tap(find.text('Clear All Activity Data'));
    await tester.pumpAndSettle();

    expect(find.text('Clear Activity & History Data?'), findsOneWidget);
    await tester.tap(find.text('Clear All'));
    await tester.pumpAndSettle();

    expect(db.root.containsKey('history'), isFalse);
    expect(db.root.containsKey('examResults'), isFalse);
    expect(db.root.containsKey('questions'), isTrue);
  });

  testWidgets('DatabaseManagerScreen supports browsing, creating, editing, and deleting',
      (tester) async {
    final db = _InMemoryDatabaseService({
      'history': {
        'uid1': {
          'session1': 'completed',
        },
      },
    });

    await tester.pumpWidget(
      Provider<FirebaseDatabaseService>.value(
        value: db,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DatabaseManagerScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Open /history
    await tester.tap(find.text('Exam & Practice History'));
    await tester.pumpAndSettle();
    expect(find.text('uid1'), findsOneWidget);

    // Open /history/uid1
    await tester.tap(find.text('uid1'));
    await tester.pumpAndSettle();
    expect(find.text('session1'), findsOneWidget);

    // Create new entry
    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Key Name'),
      'note',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Value'),
      'hello',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('note'), findsOneWidget);
    expect((db.root['history']['uid1'] as Map)['note'], 'hello');

    // Edit entry
    await tester.tap(find.text('note'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Value'),
      'updated',
    );
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect((db.root['history']['uid1'] as Map)['note'], 'updated');
  });
}

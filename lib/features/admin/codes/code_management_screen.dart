import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/constants/firebase_paths.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/helpers/map_parsing.dart';
import '../../../core/utils/id_generator.dart';
import '../../../models/activation_key_model.dart';
import '../../../services/firebase_database_service.dart';

/// Admin registration code and activation key management screen.
class CodeManagementScreen extends StatefulWidget {
  const CodeManagementScreen({super.key});

  @override
  State<CodeManagementScreen> createState() => _CodeManagementScreenState();
}

class _CodeManagementScreenState extends State<CodeManagementScreen> {
  bool _loading = true;
  List<ActivationKeyModel> _keys = [];
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    _loadKeys();
  }

  Future<void> _loadKeys() async {
    setState(() => _loading = true);
    try {
      final db = context.read<FirebaseDatabaseService>();
      final map = await db.getMap(FirebasePaths.activationKeys);
      final List<ActivationKeyModel> list = [];

      if (map != null) {
        map.forEach((k, v) {
          final item = toStringMap(v);
          list.add(ActivationKeyModel.fromMap(item, key: k));
        });
      }

      setState(() {
        _keys = list;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _generateKeys(int count) async {
    setState(() => _generating = true);
    try {
      final db = context.read<FirebaseDatabaseService>();
      final Map<String, Object?> updates = {};
      final now = DateTime.now().toUtc().toString().split(' ').first;

      for (int i = 0; i < count; i++) {
        final code = IdGenerator.registrationCode();
        updates['${FirebasePaths.activationKeys}/$code'] = {
          'key': code,
          'used': false,
          'usedBy': '',
          'usedDate': '',
          'createdAt': now,
        };
      }

      await db.update(updates);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Generated $count new registration code(s)!'),
            backgroundColor: Colors.green,
          ),
        );
        _loadKeys();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate codes: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unused = _keys.where((k) => !k.used).toList();
    final used = _keys.where((k) => k.used).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Registration Code Generator'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadKeys,
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: 'Unused / Active (${unused.length})'),
              Tab(text: 'Redeemed (${used.length})'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add_card),
                        label: const Text('Generate 1 Code'),
                        onPressed: _generating ? null : () => _generateKeys(1),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.library_add),
                        label: const Text('Generate 5 Codes'),
                        onPressed: _generating ? null : () => _generateKeys(5),
                      ),
                    ),
                  ],
                ),
              ),
              if (_generating) const LinearProgressIndicator(),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : TabBarView(
                        children: [
                          _buildCodeList(unused, isRedeemed: false),
                          _buildCodeList(used, isRedeemed: true),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCodeList(List<ActivationKeyModel> list, {required bool isRedeemed}) {
    if (list.isEmpty) {
      return Center(
        child: Text(isRedeemed ? 'No codes redeemed yet.' : 'No active unused codes available.'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final key = list[index];
        return Card(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: ListTile(
            leading: Icon(
              isRedeemed ? Icons.check_circle : Icons.vpn_key_outlined,
              color: isRedeemed ? Colors.green : Colors.indigo,
            ),
            title: Text(
              key.key,
              style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace'),
            ),
            subtitle: Text(
              isRedeemed
                  ? 'Used by: ${key.usedBy}  •  Date: ${key.usedDate}'
                  : 'Created: ${key.createdAt}',
            ),
            trailing: isRedeemed
                ? const Chip(label: Text('REDEEMED'), visualDensity: VisualDensity.compact)
                : IconButton(
                    icon: const Icon(Icons.copy),
                    tooltip: 'Copy Code',
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(ClipboardData(text: key.key));
                      messenger.showSnackBar(
                        SnackBar(content: Text('Copied code ${key.key}')),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

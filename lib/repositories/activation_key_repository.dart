import '../app/constants/firebase_paths.dart';
import '../models/activation_key_model.dart';
import '../services/firebase_database_service.dart';

abstract class ActivationKeyRepository {
  Future<ActivationKeyModel?> fetchActivationKey(String key);
  Future<void> redeemActivationKey({
    required String key,
    required String userIdentifier,
    required String usedDate,
  });
}

class FirebaseActivationKeyRepository implements ActivationKeyRepository {
  FirebaseActivationKeyRepository(this._db);

  final FirebaseDatabaseService _db;

  @override
  Future<ActivationKeyModel?> fetchActivationKey(String key) async {
    final map = await _db.getMap(FirebasePaths.activationKey(key));
    if (map == null) return null;
    return ActivationKeyModel.fromMap(map, key: key);
  }

  @override
  Future<void> redeemActivationKey({
    required String key,
    required String userIdentifier,
    required String usedDate,
  }) async {
    final path = FirebasePaths.activationKey(key);
    final raw = await _db.getMap(path);
    if (raw == null) return;

    final updated = Map<String, dynamic>.from(raw);
    updated['used'] = true;
    updated['usedBy'] = userIdentifier;
    updated['usedDate'] = usedDate;

    await _db.update({path: updated});
  }
}

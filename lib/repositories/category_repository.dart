import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import '../models/category_model.dart';
import '../services/firebase_database_service.dart';

/// Category access. Categories are always loaded dynamically from Firebase.
abstract class CategoryRepository {
  /// Categories sorted by `order` then name. Inactive ones are excluded
  /// unless [activeOnly] is false (admin screens).
  Future<List<CategoryModel>> fetchCategories({bool activeOnly = true});

  Stream<List<CategoryModel>> watchCategories({bool activeOnly = true});

  Future<void> saveCategory(CategoryModel category);

  Future<void> deleteCategory(String categoryId);
}

class FirebaseCategoryRepository implements CategoryRepository {
  FirebaseCategoryRepository(this._db);

  final FirebaseDatabaseService _db;

  @override
  Future<List<CategoryModel>> fetchCategories({bool activeOnly = true}) async {
    final map = await _db.getMap(FirebasePaths.categories);
    return _parseCategoryMap(map, activeOnly: activeOnly);
  }

  @override
  Stream<List<CategoryModel>> watchCategories({bool activeOnly = true}) {
    return _db.watchMap(FirebasePaths.categories).map(
          (map) => _parseCategoryMap(map, activeOnly: activeOnly),
        );
  }

  @override
  Future<void> saveCategory(CategoryModel category) async {
    await _db.update({
      FirebasePaths.category(category.id): category.toMap(),
    });
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await _db.remove(FirebasePaths.category(categoryId));
  }

  List<CategoryModel> _parseCategoryMap(
    Map<String, dynamic>? map, {
    required bool activeOnly,
  }) {
    if (map == null) return const [];

    final categories = <CategoryModel>[];
    for (final entry in map.entries) {
      final data = toStringMap(entry.value);
      if (data.isEmpty) continue;
      final category = CategoryModel.fromMap(data, id: entry.key);
      if (category.name.isEmpty) continue; // skip malformed records
      if (activeOnly && !category.isActive) continue;
      categories.add(category);
    }
    categories.sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.name.compareTo(b.name);
    });
    return categories;
  }
}

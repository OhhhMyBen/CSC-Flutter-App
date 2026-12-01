import '../app/constants/firebase_paths.dart';
import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';
import '../models/category_model.dart';
import '../models/content_status.dart';
import '../services/firebase_database_service.dart';

/// Category access derived directly from `/questions/{category}` so the
/// question bank is the single source of truth for categories.
abstract class CategoryRepository {
  /// Categories sorted by name.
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
    final map = await _db.getMap(FirebasePaths.questions);
    return _parseCategoriesFromQuestions(map);
  }

  @override
  Stream<List<CategoryModel>> watchCategories({bool activeOnly = true}) {
    return _db.watchMap(FirebasePaths.questions).map(
          _parseCategoriesFromQuestions,
        );
  }

  @override
  Future<void> saveCategory(CategoryModel category) async {
    final oldName = category.id.trim();
    final newName = category.name.trim();
    if (oldName.isEmpty || newName.isEmpty || oldName == newName) {
      return;
    }

    // Rename the category node under /questions and update each question's category field.
    final oldQuestions = await _db.getMap(FirebasePaths.questionsOf(oldName));
    if (oldQuestions == null || oldQuestions.isEmpty) {
      return;
    }

    final migrated = <String, dynamic>{};
    for (final entry in oldQuestions.entries) {
      final data = toStringMap(entry.value);
      if (data.isEmpty) continue;
      data['category'] = newName;
      migrated[entry.key] = data;
    }

    await _db.update({
      FirebasePaths.questionsOf(newName): migrated,
      FirebasePaths.questionsOf(oldName): null,
    });
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await _db.remove(FirebasePaths.questionsOf(categoryId));
  }

  List<CategoryModel> _parseCategoriesFromQuestions(Map<String, dynamic>? map) {
    if (map == null) return const [];

    final keys = map.keys.toList()..sort();
    final now = nowUtc();
    final categories = <CategoryModel>[];
    for (int i = 0; i < keys.length; i++) {
      final name = keys[i];
      final questionsMap = toStringMap(map[name]);
      final count = questionsMap.length;
      categories.add(
        CategoryModel(
          id: name,
          name: name,
          description: '$count question${count == 1 ? '' : 's'}',
          status: ContentStatus.active,
          order: i + 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    return categories;
  }
}

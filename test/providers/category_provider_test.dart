import 'dart:async';

import 'package:csc_app/models/category_model.dart';
import 'package:csc_app/models/content_status.dart';
import 'package:csc_app/providers/category_provider.dart';
import 'package:csc_app/repositories/category_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCategoryRepository implements CategoryRepository {
  List<CategoryModel> categories = [
    CategoryModel.fromMap({
      'id': 'General Information',
      'name': 'General Information',
      'description': 'Philippine Constitution and Laws',
      'order': 1,
      'status': ContentStatus.active.value,
    }),
    CategoryModel.fromMap({
      'id': 'Numerical Ability',
      'name': 'Numerical Ability',
      'description': 'Math word problems and algebra',
      'order': 2,
      'status': ContentStatus.active.value,
    }),
  ];

  final controller = StreamController<List<CategoryModel>>.broadcast();

  @override
  Future<List<CategoryModel>> fetchCategories({bool activeOnly = true}) async {
    if (activeOnly) {
      return categories.where((c) => c.isActive).toList();
    }
    return categories;
  }

  @override
  Stream<List<CategoryModel>> watchCategories({bool activeOnly = true}) {
    return controller.stream;
  }

  @override
  Future<void> saveCategory(CategoryModel category) async {
    final index = categories.indexWhere((c) => c.id == category.id);
    if (index >= 0) {
      categories[index] = category;
    } else {
      categories.add(category);
    }
    controller.add(categories);
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    categories.removeWhere((c) => c.id == categoryId);
    controller.add(categories);
  }
}

void main() {
  late FakeCategoryRepository repo;
  late CategoryProvider provider;

  setUp(() {
    repo = FakeCategoryRepository();
    provider = CategoryProvider(categoryRepository: repo);
  });

  test('loads categories successfully', () async {
    expect(provider.categories, isEmpty);
    await provider.loadCategories();
    expect(provider.categories.length, 2);
    expect(provider.categories.first.name, 'General Information');
  });

  test('saves category and reloads list', () async {
    await provider.loadCategories();
    expect(provider.categories.length, 2);

    final newCat = CategoryModel.fromMap({
      'id': 'Verbal Ability',
      'name': 'Verbal Ability',
      'description': 'Grammar and Reading Comprehension',
      'order': 3,
      'status': ContentStatus.active.value,
    });

    final ok = await provider.saveCategory(newCat);
    expect(ok, isTrue);
    expect(provider.categories.length, 3);
  });

  test('deletes category', () async {
    await provider.loadCategories();
    expect(provider.categories.length, 2);

    final ok = await provider.deleteCategory('Numerical Ability');
    expect(ok, isTrue);
    expect(provider.categories.length, 1);
    expect(provider.categories.first.id, 'General Information');
  });
}

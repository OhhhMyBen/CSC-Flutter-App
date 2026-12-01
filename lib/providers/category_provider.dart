import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/errors/app_exception.dart';
import '../models/category_model.dart';
import '../repositories/category_repository.dart';

class CategoryProvider extends ChangeNotifier {
  CategoryProvider({required CategoryRepository categoryRepository})
      : _categoryRepository = categoryRepository;

  final CategoryRepository _categoryRepository;

  List<CategoryModel> _categories = [];
  bool _isLoading = false;
  String? _errorMessage;
  StreamSubscription<List<CategoryModel>>? _subscription;

  List<CategoryModel> get categories => List.unmodifiable(_categories);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Loads categories from database.
  Future<void> loadCategories({bool activeOnly = true}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _categories = await _categoryRepository.fetchCategories(activeOnly: activeOnly);
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load categories.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Starts real-time subscription to category changes.
  void watchCategories({bool activeOnly = true}) {
    _subscription?.cancel();
    _subscription = _categoryRepository.watchCategories(activeOnly: activeOnly).listen(
      (list) {
        _categories = list;
        _errorMessage = null;
        _isLoading = false;
        notifyListeners();
      },
      onError: (Object e) {
        _errorMessage = 'Category subscription error.';
        notifyListeners();
      },
    );
  }

  Future<bool> saveCategory(CategoryModel category) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _categoryRepository.saveCategory(category);
      await loadCategories(activeOnly: false);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to save category.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteCategory(String categoryId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _categoryRepository.deleteCategory(categoryId);
      await loadCategories(activeOnly: false);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to delete category.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../models/question_model.dart';
import '../repositories/question_repository.dart';

class QuestionProvider extends ChangeNotifier {
  QuestionProvider({required QuestionRepository questionRepository})
      : _questionRepository = questionRepository;

  final QuestionRepository _questionRepository;

  List<QuestionModel> _questions = [];
  Map<String, List<QuestionModel>> _allQuestionsByCategory = {};
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _selectedCategory;
  String? _selectedDifficulty;
  String _searchQuery = '';

  StreamSubscription<List<QuestionModel>>? _subscription;

  List<QuestionModel> get questions => List.unmodifiable(_filteredQuestions);
  Map<String, List<QuestionModel>> get allQuestionsByCategory =>
      Map.unmodifiable(_allQuestionsByCategory);
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get selectedCategory => _selectedCategory;
  String? get selectedDifficulty => _selectedDifficulty;
  String get searchQuery => _searchQuery;

  List<QuestionModel> get _filteredQuestions {
    return _questions.where((q) {
      if (_selectedDifficulty != null &&
          _selectedDifficulty!.isNotEmpty &&
          _selectedDifficulty!.toLowerCase() != 'all') {
        if (q.difficulty.toLowerCase() != _selectedDifficulty!.toLowerCase()) {
          return false;
        }
      }
      if (_searchQuery.trim().isNotEmpty) {
        final query = _searchQuery.trim().toLowerCase();
        final inQuestion = q.question.toLowerCase().contains(query);
        final inId = q.id.toLowerCase().contains(query);
        final inChoices = q.choices.values.any((c) => c.toLowerCase().contains(query));
        if (!inQuestion && !inId && !inChoices) return false;
      }
      return true;
    }).toList();
  }

  void setSelectedCategory(String? category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    if (category != null && category.isNotEmpty) {
      loadQuestionsForCategory(category, activeOnly: false);
    } else {
      loadAllQuestions(activeOnly: false);
    }
  }

  void setSelectedDifficulty(String? difficulty) {
    _selectedDifficulty = difficulty;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> loadQuestionsForCategory(
    String category, {
    bool activeOnly = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _questions = await _questionRepository.fetchQuestionsByCategory(
        category,
        activeOnly: activeOnly,
      );
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load questions.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAllQuestions({bool activeOnly = false}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _allQuestionsByCategory =
          await _questionRepository.fetchAllQuestions(activeOnly: activeOnly);
      final flatList = <QuestionModel>[];
      for (final list in _allQuestionsByCategory.values) {
        flatList.addAll(list);
      }
      _questions = flatList;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load all questions.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveQuestion(
    QuestionModel question, {
    String? previousCategory,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _questionRepository.saveQuestion(
        question,
        previousCategory: previousCategory,
      );
      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        await loadQuestionsForCategory(_selectedCategory!, activeOnly: false);
      } else {
        await loadAllQuestions(activeOnly: false);
      }
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to save question.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteQuestion(String category, String questionId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _questionRepository.deleteQuestion(category, questionId);
      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        await loadQuestionsForCategory(_selectedCategory!, activeOnly: false);
      } else {
        await loadAllQuestions(activeOnly: false);
      }
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to delete question.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> importQuestions(List<QuestionModel> questions) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _questionRepository.importQuestions(questions);
      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        await loadQuestionsForCategory(_selectedCategory!, activeOnly: false);
      } else {
        await loadAllQuestions(activeOnly: false);
      }
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to import questions.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

/// Spaced-repetition schedule for a question, stored at
/// `/reviewSchedules/{uid}/{questionId}`. Extensible for future algorithms.
class ReviewScheduleModel {
  const ReviewScheduleModel({
    required this.questionId,
    required this.userId,
    required this.intervalDays,
    required this.easeFactor,
    required this.repetitions,
    required this.nextReviewAt,
    this.lastReviewedAt,
  });

  /// Initial intervals in days after consecutive correct answers
  /// (a wrong answer is due the same day).
  static const List<int> intervalLadder = [1, 3, 7, 14, 30];

  final String questionId;
  final String userId;
  final int intervalDays;
  final double easeFactor;
  final int repetitions;
  final DateTime nextReviewAt;
  final DateTime? lastReviewedAt;

  /// Returns the schedule after a review attempt.
  ReviewScheduleModel afterReview({required bool correct, DateTime? now}) {
    final reviewedAt = (now ?? nowUtc()).toUtc();
    if (!correct) {
      return ReviewScheduleModel(
        questionId: questionId,
        userId: userId,
        intervalDays: 0,
        easeFactor: easeFactor,
        repetitions: 0,
        nextReviewAt: reviewedAt,
        lastReviewedAt: reviewedAt,
      );
    }
    final step = repetitions.clamp(0, intervalLadder.length - 1);
    final days = intervalLadder[step];
    return ReviewScheduleModel(
      questionId: questionId,
      userId: userId,
      intervalDays: days,
      easeFactor: easeFactor,
      repetitions: repetitions + 1,
      nextReviewAt: reviewedAt.add(Duration(days: days)),
      lastReviewedAt: reviewedAt,
    );
  }

  factory ReviewScheduleModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return ReviewScheduleModel(
      questionId: asString(map['questionId'], id ?? ''),
      userId: asString(map['userId']),
      intervalDays: asInt(map['intervalDays']),
      easeFactor: asDouble(map['easeFactor'], 2.5),
      repetitions: asInt(map['repetitions']),
      nextReviewAt: parseIso(map['nextReviewAt']) ?? nowUtc(),
      lastReviewedAt: parseIso(map['lastReviewedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'questionId': questionId,
        'userId': userId,
        'intervalDays': intervalDays,
        'easeFactor': easeFactor,
        'repetitions': repetitions,
        'nextReviewAt': nextReviewAt.toIsoUtc(),
        'lastReviewedAt': lastReviewedAt?.toIsoUtc(),
      };
}

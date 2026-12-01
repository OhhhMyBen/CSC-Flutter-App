import 'dart:math';

import '../../models/question_model.dart';
import '../../models/review_schedule_model.dart';

/// Prioritized question selection for Practice Mode and Mock Exams.
///
/// 1. Unanswered questions and due weak-topic questions appear first so
///    already-answered questions are deferred until later.
/// 2. Remaining weak-topic questions appear next.
/// 3. Previously answered questions reappear only after unseen/weak questions
///    are exhausted.
class QuestionSelector {
  const QuestionSelector._();

  static List<QuestionModel> select({
    required List<QuestionModel> available,
    required int count,
    Set<String> completedIds = const <String>{},
    Set<String> weakTopicIds = const <String>{},
    Map<String, ReviewScheduleModel> reviewSchedules = const {},
    bool shuffle = true,
    DateTime? now,
    Random? random,
  }) {
    if (available.isEmpty || count <= 0) return const [];

    final currentTime = (now ?? DateTime.now().toUtc()).toUtc();
    final tier1 = <QuestionModel>[]; // Unseen or due weak topics
    final tier2 = <QuestionModel>[]; // Deferred weak topics
    final tier3 = <QuestionModel>[]; // Previously answered non-weak questions

    for (final q in available) {
      final isWeak = weakTopicIds.contains(q.id);
      final isCompleted = completedIds.contains(q.id);

      if (isWeak) {
        final schedule = reviewSchedules[q.id];
        final isDue =
            schedule == null || !schedule.nextReviewAt.isAfter(currentTime);
        if (isDue) {
          tier1.add(q);
        } else {
          tier2.add(q);
        }
      } else if (!isCompleted) {
        tier1.add(q);
      } else {
        tier3.add(q);
      }
    }

    if (shuffle) {
      final rng = random ?? Random();
      tier1.shuffle(rng);
      tier2.shuffle(rng);
      tier3.shuffle(rng);
    }

    final ordered = <QuestionModel>[
      ...tier1,
      ...tier2,
      ...tier3,
    ];
    final takeCount = count.clamp(1, ordered.length).toInt();
    return ordered.take(takeCount).toList(growable: false);
  }
}

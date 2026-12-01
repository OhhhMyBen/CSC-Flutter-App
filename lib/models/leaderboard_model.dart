import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

/// A privacy-safe leaderboard row stored at `/leaderboard/{uid}`.
class LeaderboardModel {
  const LeaderboardModel({
    required this.uid,
    required this.displayName,
    required this.accuracy,
    required this.bestMockScore,
    required this.completedExams,
    required this.updatedAt,
  });

  final String uid;

  /// Never a full name or email, e.g. "Juan C.".
  final String displayName;
  final double accuracy;
  final double bestMockScore;
  final int completedExams;
  final DateTime updatedAt;

  factory LeaderboardModel.fromMap(Map<String, dynamic> map, {String? uid}) {
    return LeaderboardModel(
      uid: asString(map['uid'], uid ?? ''),
      displayName: asString(map['displayName'], 'Reviewer'),
      accuracy: asDouble(map['accuracy']),
      bestMockScore: asDouble(map['bestMockScore']),
      completedExams: asInt(map['completedExams']),
      updatedAt: parseIso(map['updatedAt']) ?? nowUtc(),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        'accuracy': accuracy,
        'bestMockScore': bestMockScore,
        'completedExams': completedExams,
        'updatedAt': updatedAt.toIsoUtc(),
      };
}

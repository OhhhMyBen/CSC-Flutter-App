import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

enum ReportType {
  incorrectAnswer('Incorrect Answer'),
  incorrectQuestion('Incorrect Question'),
  spellingGrammar('Spelling/Grammar'),
  duplicateQuestion('Duplicate Question'),
  unclearQuestion('Unclear Question'),
  other('Other');

  const ReportType(this.value);

  /// Stored value, also used as the display label.
  final String value;

  static ReportType fromValue(Object? value) {
    final text = value?.toString();
    for (final type in ReportType.values) {
      if (type.value == text) return type;
    }
    return other;
  }
}

enum ReportStatus {
  pending,
  reviewing,
  resolved,
  rejected;

  String get value => name;

  static ReportStatus fromValue(Object? value) {
    final text = value?.toString().toLowerCase();
    for (final status in ReportStatus.values) {
      if (status.name == text) return status;
    }
    return pending;
  }
}

/// A student's report about a question, stored at `/questionReports/{id}`.
class QuestionReportModel {
  const QuestionReportModel({
    required this.id,
    required this.questionId,
    required this.category,
    required this.userId,
    required this.type,
    required this.message,
    required this.status,
    required this.createdAt,
    this.reviewedAt,
    this.reviewedBy,
  });

  final String id;
  final String questionId;
  final String category;
  final String userId;
  final ReportType type;
  final String message;
  final ReportStatus status;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;

  factory QuestionReportModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return QuestionReportModel(
      id: asString(map['id'], id ?? ''),
      questionId: asString(map['questionId']),
      category: asString(map['category']),
      userId: asString(map['userId']),
      type: ReportType.fromValue(map['type']),
      message: asString(map['message']),
      status: ReportStatus.fromValue(map['status']),
      createdAt: parseIso(map['createdAt']) ?? nowUtc(),
      reviewedAt: parseIso(map['reviewedAt']),
      reviewedBy: asNullableString(map['reviewedBy']),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'questionId': questionId,
        'category': category,
        'userId': userId,
        'type': type.value,
        'message': message,
        'status': status.value,
        'createdAt': createdAt.toIsoUtc(),
        'reviewedAt': reviewedAt?.toIsoUtc(),
        'reviewedBy': reviewedBy,
      };
}

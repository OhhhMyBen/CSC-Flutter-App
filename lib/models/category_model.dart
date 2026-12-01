import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';
import 'content_status.dart';

/// A question category stored at `/categories/{id}`.
/// Questions are stored under `/questions/{name}/{questionId}`.
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.description = '',
    this.iconName = 'folder',
    required this.status,
    required this.order,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final String iconName;
  final ContentStatus status;
  final int order;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isActive => status == ContentStatus.active;

  factory CategoryModel.fromMap(Map<String, dynamic> map, {String? id}) {
    final now = nowUtc();
    final name = asString(map['name']);
    return CategoryModel(
      id: asString(map['id'], id ?? name),
      name: name,
      description: asString(map['description']),
      iconName: asString(map['iconName'], 'folder'),
      status: ContentStatus.fromValue(map['status']),
      order: asInt(map['order']),
      createdAt: parseIso(map['createdAt']) ?? now,
      updatedAt: parseIso(map['updatedAt']) ?? now,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'iconName': iconName,
        'status': status.value,
        'order': order,
        'createdAt': createdAt.toIsoUtc(),
        'updatedAt': updatedAt.toIsoUtc(),
      };

  CategoryModel copyWith({
    String? name,
    String? description,
    String? iconName,
    ContentStatus? status,
    int? order,
  }) {
    return CategoryModel(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      iconName: iconName ?? this.iconName,
      status: status ?? this.status,
      order: order ?? this.order,
      createdAt: createdAt,
      updatedAt: nowUtc(),
    );
  }
}

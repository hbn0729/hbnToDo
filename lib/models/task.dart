
class Task {
  final String id;
  String name;
  int color; // ARGB int
  int targetDuration; // In seconds, 0 if not set
  bool isDeleted;
  int createdAt; // Timestamp

  Task({
    required this.id,
    required this.name,
    this.color = 0xFF2196F3, // Default Blue
    this.targetDuration = 0,
    this.isDeleted = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'color': color,
      'targetDuration': targetDuration,
      'isDeleted': isDeleted ? 1 : 0,
      'createdAt': createdAt,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id'],
      name: map['name'],
      color: map['color'],
      targetDuration: map['targetDuration'] ?? 0,
      isDeleted: map['isDeleted'] == 1,
      createdAt: map['createdAt'] ?? DateTime.now().millisecondsSinceEpoch,
    );
  }
}

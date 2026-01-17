
class Session {
  final String id;
  final String taskId;
  final int startTime; // Timestamp milliseconds
  final int endTime;   // Timestamp milliseconds
  final int durationSeconds;

  Session({
    required this.id,
    required this.taskId,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'taskId': taskId,
      'startTime': startTime,
      'endTime': endTime,
      'durationSeconds': durationSeconds,
    };
  }

  factory Session.fromMap(Map<String, dynamic> map) {
    return Session(
      id: map['id'],
      taskId: map['taskId'],
      startTime: map['startTime'],
      endTime: map['endTime'],
      durationSeconds: map['durationSeconds'],
    );
  }
}

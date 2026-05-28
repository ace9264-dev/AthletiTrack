import 'package:equatable/equatable.dart';

class AttendanceSession extends Equatable {
  final String id;
  final String date;
  final String time;
  final String title;

  const AttendanceSession({
    required this.id,
    required this.date,
    required this.time,
    required this.title,
  });

  factory AttendanceSession.fromJson(Map<String, dynamic> json) {
    return AttendanceSession(
      id: json['id'] ?? '',
      date: json['date'] ?? '',
      time: json['time'] ?? '',
      title: json['title'] ?? '',
    );
  }

  @override
  List<Object?> get props => [id, date];
}

class AthleteAttendance extends Equatable {
  final String athleteId;
  final String athleteName;
  final String skillLevel;
  final List<SessionStatus> sessions;

  const AthleteAttendance({
    required this.athleteId,
    required this.athleteName,
    required this.skillLevel,
    required this.sessions,
  });

  factory AthleteAttendance.fromJson(Map<String, dynamic> json) {
    return AthleteAttendance(
      athleteId: json['athlete_id'] ?? '',
      athleteName: json['athlete_name'] ?? '',
      skillLevel: json['skill_level'] ?? 'Intermediate',
      sessions: (json['sessions'] as List? ?? [])
          .map((s) => SessionStatus.fromJson(s))
          .toList(),
    );
  }

  @override
  List<Object?> get props => [athleteId, athleteName];
}

class SessionStatus extends Equatable {
  final String sessionId;
  final String date;
  final String time;
  final String status; // present, absent, excused
  final String? proofId;
  final String type;

  const SessionStatus({
    required this.sessionId,
    required this.date,
    required this.time,
    required this.status,
    this.proofId,
    required this.type,
  });

  factory SessionStatus.fromJson(Map<String, dynamic> json) {
    return SessionStatus(
      sessionId: json['session_id'] ?? '',
      date: json['date'] ?? '',
      time: json['time'] ?? '',
      status: json['status'] ?? 'absent',
      proofId: json['proof_id'],
      type: json['type'] ?? '',
    );
  }

  bool get isPresent => status == 'present';
  bool get isAbsent => status == 'absent';
  bool get isExcused => status == 'excused';

  @override
  List<Object?> get props => [sessionId, status];
}

class AttendanceTable extends Equatable {
  final List<AthleteAttendance> athletes;
  final List<AttendanceSession> sessions;

  const AttendanceTable({
    required this.athletes,
    required this.sessions,
  });

  factory AttendanceTable.fromJson(Map<String, dynamic> json) {
    return AttendanceTable(
      athletes: (json['athletes'] as List? ?? [])
          .map((a) => AthleteAttendance.fromJson(a))
          .toList(),
      sessions: (json['sessions'] as List? ?? [])
          .map((s) => AttendanceSession.fromJson(s))
          .toList(),
    );
  }

  @override
  List<Object?> get props => [athletes.length, sessions.length];
}

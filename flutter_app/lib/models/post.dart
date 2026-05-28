import 'package:equatable/equatable.dart';

class DayIndicator extends Equatable {
  final String day;
  final bool scheduled;

  const DayIndicator({required this.day, required this.scheduled});

  factory DayIndicator.fromJson(Map<String, dynamic> json) {
    return DayIndicator(
      day: json['day'] ?? '',
      scheduled: json['scheduled'] ?? false,
    );
  }

  @override
  List<Object?> get props => [day, scheduled];
}

class Post extends Equatable {
  final String id;
  final String teamId;
  final String type; // announcement, one_time, weekly
  final String? title;
  final String? description;
  final Map<String, dynamic>? scheduleData;
  final String skillLevelFilter;
  final List<DayIndicator>? dayIndicators;
  final Map<String, dynamic>? myProof;
  final DateTime? createdAt;

  const Post({
    required this.id,
    required this.teamId,
    required this.type,
    this.title,
    this.description,
    this.scheduleData,
    this.skillLevelFilter = 'All',
    this.dayIndicators,
    this.myProof,
    this.createdAt,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    List<DayIndicator>? indicators;
    if (json['day_indicators'] != null) {
      indicators = (json['day_indicators'] as List)
          .map((d) => DayIndicator.fromJson(d))
          .toList();
    }

    return Post(
      id: json['id'] ?? '',
      teamId: json['team_id'] ?? '',
      type: json['type'] ?? '',
      title: json['title'],
      description: json['description'],
      scheduleData: json['schedule_data'] is Map 
          ? json['schedule_data'] 
          : null,
      skillLevelFilter: json['skill_level_filter'] ?? 'All',
      dayIndicators: indicators,
      myProof: json['my_proof'] is Map ? json['my_proof'] : null,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : null,
    );
  }

  String get displayTitle {
    if (title != null && title!.isNotEmpty) return title!;
    if (type == 'announcement') return 'Announcement';
    if (type == 'weekly') return 'Weekly Schedule';
    return 'Training Session';
  }

  String get displayTime {
    if (scheduleData == null) return '';
    final start = scheduleData!['start_time'] ?? '';
    final end = scheduleData!['end_time'] ?? '';
    if (start.isNotEmpty && end.isNotEmpty) {
      return '$start - $end';
    }
    return start;
  }

  String? get sessionDate {
    return scheduleData?['date'];
  }

  List<int>? get weeklyDays {
    final days = scheduleData?['days_of_week'];
    if (days is List) {
      return days.map((d) => d as int).toList();
    }
    return null;
  }

  bool get isWeekly => type == 'weekly';
  bool get isOneTime => type == 'one_time';
  bool get isAnnouncement => type == 'announcement';

  @override
  List<Object?> get props => [id, teamId, type];
}

import 'package:equatable/equatable.dart';

class Team extends Equatable {
  final String id;
  final String coachId;
  final String name;
  final String? description;
  final String? category;
  final String? logoUrl;
  final String teamCode;
  final int memberCount;
  final String? nextTraining;
  final String? mySkillLevel;
  final DateTime? createdAt;

  const Team({
    required this.id,
    required this.coachId,
    required this.name,
    this.description,
    this.category,
    this.logoUrl,
    required this.teamCode,
    this.memberCount = 0,
    this.nextTraining,
    this.mySkillLevel,
    this.createdAt,
  });

  factory Team.fromJson(Map<String, dynamic> json) {
    return Team(
      id: json['id'] ?? '',
      coachId: json['coach_id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      category: json['category'],
      logoUrl: json['logo_url'],
      teamCode: json['team_code'] ?? '',
      memberCount: json['member_count'] ?? 0,
      nextTraining: json['next_training'],
      mySkillLevel: json['my_skill_level'],
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'coach_id': coachId,
    'name': name,
    'description': description,
    'category': category,
    'logo_url': logoUrl,
    'team_code': teamCode,
    'member_count': memberCount,
    'next_training': nextTraining,
    'my_skill_level': mySkillLevel,
    'created_at': createdAt?.toIso8601String(),
  };

  @override
  List<Object?> get props => [id, name, coachId];
}

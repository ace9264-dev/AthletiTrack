import 'package:flutter/material.dart';
import 'package:athletitrack/services/api_service.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';

class TeamMembersScreen extends StatefulWidget {
  final String teamId;

  const TeamMembersScreen({super.key, required this.teamId});

  @override
  State<TeamMembersScreen> createState() => _TeamMembersScreenState();
}

class _TeamMembersScreenState extends State<TeamMembersScreen> {
  final ApiService _api = ApiService();
  List<dynamic> _members = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      _api.initialize();
      final result = await _api.getTeamMembers(widget.teamId);
      if (result['success'] == true) {
        setState(() {
          _members = result['data'] ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSkillLevel(String athleteId, String newLevel) async {
    try {
      final result = await _api.updateSkillLevel(widget.teamId, athleteId, newLevel);
      if (result['success'] == true) {
        Helpers.showSnackBar(context, 'Skill level updated');
        _loadMembers();
      } else {
        Helpers.showSnackBar(context, 'Failed to update', isError: true);
      }
    } catch (e) {
      Helpers.showSnackBar(context, 'Network error', isError: true);
    }
  }

  Color _getSkillColor(String level) {
    switch (level) {
      case 'Beginner':
        return Colors.green;
      case 'Intermediate':
        return Colors.orange;
      case 'Expert':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team Members'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _members.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_outline, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        'No Members Yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _members.length,
                  itemBuilder: (context, index) {
                    final member = _members[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppConstants.primaryColor.withOpacity(0.1),
                          child: Text(
                            (member['full_name'] ?? '?').substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              color: AppConstants.primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(member['full_name'] ?? 'Unknown'),
                        subtitle: Text(member['email'] ?? ''),
                        trailing: PopupMenuButton<String>(
                          initialValue: member['skill_level'],
                          onSelected: (value) => _updateSkillLevel(member['user_id'], value),
                          itemBuilder: (context) => AppConstants.skillLevels.map((level) {
                            return PopupMenuItem(
                              value: level,
                              child: Row(
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: _getSkillColor(level),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(level),
                                ],
                              ),
                            );
                          }).toList(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getSkillColor(member['skill_level']).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              member['skill_level'] ?? 'Intermediate',
                              style: TextStyle(
                                fontSize: 12,
                                color: _getSkillColor(member['skill_level']),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

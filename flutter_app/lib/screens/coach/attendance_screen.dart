import 'package:flutter/material.dart';
import 'package:athletitrack/models/attendance.dart';
import 'package:athletitrack/services/api_service.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';

class AttendanceScreen extends StatefulWidget {
  final String teamId;

  const AttendanceScreen({super.key, required this.teamId});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final ApiService _api = ApiService();
  AttendanceTable? _attendanceData;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAttendance();
  }

  Future<void> _loadAttendance() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      _api.initialize();
      final result = await _api.getAttendanceTable(widget.teamId);

      if (result['success'] == true) {
        setState(() {
          _attendanceData = AttendanceTable.fromJson(result['data']);
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = result['message'] ?? 'Failed to load attendance';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Network error. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _exportToExcel() async {
    try {
      Helpers.showLoadingDialog(context);
      await _api.exportAttendance(widget.teamId);
      Helpers.hideLoadingDialog(context);
      Helpers.showSnackBar(context, 'Attendance exported successfully');
    } catch (e) {
      Helpers.hideLoadingDialog(context);
      Helpers.showSnackBar(context, 'Export failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _exportToExcel,
            tooltip: 'Export to Excel',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAttendance,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadAttendance,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_attendanceData == null || _attendanceData!.athletes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'No attendance data',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return _buildAttendanceTable();
  }

  Widget _buildAttendanceTable() {
    final athletes = _attendanceData!.athletes;
    final sessions = _attendanceData!.sessions;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: DataTable(
              horizontalMargin: 16,
              columnSpacing: 24,
              headingRowColor: MaterialStateProperty.all(
                AppConstants.primaryColor.withOpacity(0.1),
              ),
              columns: [
                const DataColumn(
                  label: Text(
                    'Athlete',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  label: Text(
                    'Skill',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...sessions.map((session) {
                  return DataColumn(
                    label: Tooltip(
                      message: '${session.date} ${session.time}',
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Helpers.formatDate(session.date),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            session.time,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
              rows: athletes.map((athlete) {
                return DataRow(
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: AppConstants.primaryColor.withOpacity(0.1),
                            child: Text(
                              athlete.athleteName.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppConstants.primaryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(athlete.athleteName),
                        ],
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _getSkillLevelColor(athlete.skillLevel).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          athlete.skillLevel,
                          style: TextStyle(
                            fontSize: 11,
                            color: _getSkillLevelColor(athlete.skillLevel),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    ...athlete.sessions.map((session) {
                      return DataCell(
                        GestureDetector(
                          onTap: () => _showSessionDetails(athlete, session),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Helpers.getStatusColor(session.status),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Icon(
                                _getStatusIcon(session.status),
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Color _getSkillLevelColor(String level) {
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

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'present':
        return Icons.check;
      case 'absent':
        return Icons.close;
      case 'excused':
        return Icons.help_outline;
      default:
        return Icons.remove;
    }
  }

  void _showSessionDetails(AthleteAttendance athlete, SessionStatus session) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                athlete.athleteName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${Helpers.formatDate(session.date)} • ${session.time}',
                style: TextStyle(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Helpers.getStatusColor(session.status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      _getStatusIcon(session.status),
                      color: Helpers.getStatusColor(session.status),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Status: ${Helpers.getStatusLabel(session.status)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Helpers.getStatusColor(session.status),
                      ),
                    ),
                  ],
                ),
              ),
              if (session.proofId != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    // Navigate to proof review
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('View Proof'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      },
    );
  }
}

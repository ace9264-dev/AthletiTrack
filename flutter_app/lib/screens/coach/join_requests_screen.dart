import 'package:flutter/material.dart';
import 'package:athletitrack/services/api_service.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';

class JoinRequestsScreen extends StatefulWidget {
  final String teamId;

  const JoinRequestsScreen({super.key, required this.teamId});

  @override
  State<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends State<JoinRequestsScreen> {
  final ApiService _api = ApiService();
  List<dynamic> _requests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    try {
      _api.initialize();
      final result = await _api.getJoinRequests(widget.teamId);
      if (result['success'] == true) {
        setState(() {
          _requests = result['data'] ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _approveRequest(String requestId) async {
    try {
      final result = await _api.approveJoinRequest(widget.teamId, requestId);
      if (result['success'] == true) {
        Helpers.showSnackBar(context, 'Request approved');
        _loadRequests();
      } else {
        Helpers.showSnackBar(context, result['message'] ?? 'Failed', isError: true);
      }
    } catch (e) {
      Helpers.showSnackBar(context, 'Network error', isError: true);
    }
  }

  Future<void> _rejectRequest(String requestId) async {
    try {
      final result = await _api.rejectJoinRequest(widget.teamId, requestId);
      if (result['success'] == true) {
        Helpers.showSnackBar(context, 'Request rejected');
        _loadRequests();
      } else {
        Helpers.showSnackBar(context, result['message'] ?? 'Failed', isError: true);
      }
    } catch (e) {
      Helpers.showSnackBar(context, 'Network error', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Join Requests'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _requests.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        'No Pending Requests',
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
                  itemCount: _requests.length,
                  itemBuilder: (context, index) {
                    final request = _requests[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppConstants.primaryColor.withOpacity(0.1),
                          child: Text(
                            (request['full_name'] ?? '?').substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              color: AppConstants.primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(request['full_name'] ?? 'Unknown'),
                        subtitle: Text(request['email'] ?? ''),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.check_circle, color: AppConstants.successColor),
                              onPressed: () => _approveRequest(request['id']),
                            ),
                            IconButton(
                              icon: const Icon(Icons.cancel, color: AppConstants.errorColor),
                              onPressed: () => _rejectRequest(request['id']),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

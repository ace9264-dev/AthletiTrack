import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:athletitrack/blocs/auth/auth_bloc.dart';
import 'package:athletitrack/models/user.dart';
import 'package:athletitrack/services/api_service.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ApiService _api = ApiService();
  User? _user;
  bool _isLoading = true;
  final _nameController = TextEditingController();
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      _api.initialize();
      final result = await _api.getProfile();
      if (result['success'] == true) {
        setState(() {
          _user = User.fromJson(result['data']);
          _nameController.text = _user?.fullName ?? '';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateProfile() async {
    try {
      final result = await _api.updateProfile(
        fullName: _nameController.text.trim(),
      );
      if (result['success'] == true) {
        Helpers.showSnackBar(context, 'Profile updated');
        setState(() => _isEditing = false);
        _loadProfile();
      } else {
        Helpers.showSnackBar(context, 'Failed to update', isError: true);
      }
    } catch (e) {
      Helpers.showSnackBar(context, 'Network error', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        elevation: 0,
        actions: [
          if (_isEditing)
            TextButton(
              onPressed: _updateProfile,
              child: const Text('Save'),
            )
          else
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => setState(() => _isEditing = true),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _user == null
              ? const Center(child: Text('Failed to load profile'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      // Avatar
                      CircleAvatar(
                        radius: 60,
                        backgroundColor: AppConstants.primaryColor.withOpacity(0.1),
                        child: Text(
                          _user!.fullName.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Role Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: _user!.role == 'coach'
                              ? AppConstants.primaryColor.withOpacity(0.1)
                              : AppConstants.successColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _user!.role.toUpperCase(),
                          style: TextStyle(
                            color: _user!.role == 'coach'
                                ? AppConstants.primaryColor
                                : AppConstants.successColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      // Name
                      if (_isEditing)
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        )
                      else
                        _buildInfoRow(Icons.person_outline, 'Name', _user!.fullName),
                      const SizedBox(height: 16),
                      // Email
                      _buildInfoRow(Icons.email_outlined, 'Email', _user!.email),
                      const SizedBox(height: 16),
                      // Member Since
                      if (_user!.createdAt != null)
                        _buildInfoRow(
                          Icons.calendar_today_outlined,
                          'Member Since',
                          Helpers.formatDateTime(_user!.createdAt!.toIso8601String()),
                        ),
                      const SizedBox(height: 32),
                      // Logout Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            context.read<AuthBloc>().add(LogoutRequested());
                          },
                          icon: const Icon(Icons.logout),
                          label: const Text('Logout'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.errorColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

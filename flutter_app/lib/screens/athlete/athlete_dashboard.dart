import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:athletitrack/blocs/auth/auth_bloc.dart';
import 'package:athletitrack/blocs/team/team_bloc.dart';
import 'package:athletitrack/models/team.dart';
import 'package:athletitrack/screens/athlete/team_feed_screen.dart';
import 'package:athletitrack/screens/athlete/join_team_screen.dart';
import 'package:athletitrack/screens/coach/profile_screen.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';
import 'package:athletitrack/widgets/offline_banner.dart';

class AthleteDashboard extends StatefulWidget {
  const AthleteDashboard({super.key});

  @override
  State<AthleteDashboard> createState() => _AthleteDashboardState();
}

class _AthleteDashboardState extends State<AthleteDashboard> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    context.read<TeamBloc>().add(LoadTeams());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TeamBloc(),
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          title: const Text('My Teams'),
        ),
        drawer: _buildDrawer(context),
        body: Column(
          children: [
            const OfflineBanner(),
            Expanded(
              child: BlocConsumer<TeamBloc, TeamState>(
                listener: (context, state) {
                  if (state is TeamOperationSuccess) {
                    Helpers.showSnackBar(context, state.message);
                  } else if (state is TeamError) {
                    Helpers.showSnackBar(context, state.message, isError: true);
                  }
                },
                builder: (context, state) {
                  if (state is TeamLoading) {
                    return const Center(child: CircularProgressIndicator());
                  } else if (state is TeamsLoaded) {
                    if (state.teams.isEmpty) {
                      return _buildEmptyState();
                    }
                    return _buildTeamList(state.teams);
                  }
                  return const Center(child: CircularProgressIndicator());
                },
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JoinTeamScreen()),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Join Team'),
          backgroundColor: AppConstants.primaryColor,
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppConstants.successColor, AppConstants.primaryColor],
                ),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.directions_run,
                      size: 32,
                      color: AppConstants.successColor,
                    ),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Athlete',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'AthletiTrack',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About Us'),
              onTap: () {
                Navigator.pop(context);
                _showAboutDialog(context);
              },
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: AppConstants.errorColor),
              title: const Text(
                'Logout',
                style: TextStyle(color: AppConstants.errorColor),
              ),
              onTap: () {
                Navigator.pop(context);
                context.read<AuthBloc>().add(LogoutRequested());
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.group_add_outlined,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'No Teams Yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Join a team using a team code',
            style: TextStyle(color: Colors.grey.shade500),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const JoinTeamScreen()),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Join Team'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamList(List<Team> teams) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: teams.length,
      itemBuilder: (context, index) {
        final team = teams[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TeamFeedScreen(team: team),
                ),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppConstants.successColor.withOpacity(0.1),
                        backgroundImage: team.logoUrl != null
                            ? NetworkImage(team.logoUrl!)
                            : null,
                        child: team.logoUrl == null
                            ? const Icon(Icons.sports, color: AppConstants.successColor)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              team.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (team.category != null)
                              Text(
                                team.category!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (team.mySkillLevel != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _getSkillColor(team.mySkillLevel!).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            team.mySkillLevel!,
                            style: TextStyle(
                              fontSize: 12,
                              color: _getSkillColor(team.mySkillLevel!),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (team.nextTraining != null) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.event_outlined,
                          size: 16,
                          color: AppConstants.successColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Next: ${Helpers.formatDate(team.nextTraining)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppConstants.successColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Color _getSkillColor(String? level) {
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

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('About AthletiTrack'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('AthletiTrack - Athlete Training Monitoring System'),
            SizedBox(height: 8),
            Text('Version: 1.0.0'),
            SizedBox(height: 8),
            Text('Developed by: LCB-Tech'),
            SizedBox(height: 8),
            Text('Eastern Visayas State University'),
            SizedBox(height: 8),
            Text('Software Engineering Course - 2026'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

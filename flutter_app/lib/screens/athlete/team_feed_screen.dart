import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:athletitrack/blocs/post/post_bloc.dart';
import 'package:athletitrack/models/post.dart';
import 'package:athletitrack/models/team.dart';
import 'package:athletitrack/services/api_service.dart';
import 'package:athletitrack/services/notification_service.dart';
import 'package:athletitrack/services/offline_sync_service.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';
import 'package:athletitrack/widgets/offline_banner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class TeamFeedScreen extends StatefulWidget {
  final Team team;

  const TeamFeedScreen({super.key, required this.team});

  @override
  State<TeamFeedScreen> createState() => _TeamFeedScreenState();
}

class _TeamFeedScreenState extends State<TeamFeedScreen> {
  final ApiService _api = ApiService();
  final NotificationService _notifications = NotificationService();
  final OfflineSyncService _offline = OfflineSyncService();
  List<Post> _posts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _notifications.initialize();
    _loadFeed();
  }

  Future<void> _loadFeed() async {
    setState(() => _isLoading = true);
    try {
      _api.initialize();
      final result = await _api.getAthleteFeed(widget.team.id);
      if (result['success'] == true) {
        setState(() {
          _posts = (result['data'] as List)
              .map((p) => Post.fromJson(p))
              .toList();
          _isLoading = false;
        });
        // Cache for offline
        await _offline.cacheData('feed_${widget.team.id}', result['data']);
      }
    } catch (e) {
      // Try loading from cache
      final cached = await _offline.getCachedData('feed_${widget.team.id}');
      if (cached != null) {
        setState(() {
          _posts = (cached as List)
              .map((p) => Post.fromJson(p))
              .toList();
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.team.name),
        elevation: 0,
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadFeed,
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _posts.isEmpty
                      ? _buildEmptyState()
                      : _buildFeedList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.feed_outlined, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            'No Posts Yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Check back later for training sessions',
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _posts.length,
      itemBuilder: (context, index) {
        final post = _posts[index];
        if (post.isWeekly) {
          return _WeeklyScheduleCard(post: post);
        }
        return _TrainingCard(
          post: post,
          onUploadProof: () => _showUploadDialog(post),
          onSetReminder: () => _setReminder(post),
          onSubmitExcuse: () => _showExcuseDialog(post),
        );
      },
    );
  }

  Future<void> _showUploadDialog(Post post) async {
    final messageController = TextEditingController();
    File? selectedFile;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Upload Training Proof',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    post.displayTitle,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 16),
                  if (selectedFile != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppConstants.successColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle, color: AppConstants.successColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedFile!.path.split('/').last,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final picked = await picker.pickImage(
                              source: ImageSource.camera,
                              maxWidth: 1920,
                              maxHeight: 1920,
                              imageQuality: 85,
                            );
                            if (picked != null) {
                              setModalState(() {
                                selectedFile = File(picked.path);
                              });
                            }
                          },
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Camera'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.primaryColor,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final result = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['jpg', 'jpeg', 'png', 'mp4', 'pdf', 'doc', 'docx'],
                            );
                            if (result != null && result.files.single.path != null) {
                              setModalState(() {
                                selectedFile = File(result.files.single.path!);
                              });
                            }
                          },
                          icon: const Icon(Icons.folder_open),
                          label: const Text('Gallery'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.infoColor,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: messageController,
                    decoration: const InputDecoration(
                      labelText: 'Message (Optional)',
                      prefixIcon: Icon(Icons.message_outlined),
                      hintText: 'Add a note about your training...',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: selectedFile == null
                          ? null
                          : () async {
                              Navigator.pop(context);
                              await _uploadProof(post, selectedFile!, messageController.text);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.successColor,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text(
                        'Upload Proof',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _uploadProof(Post post, File file, String message) async {
    try {
      Helpers.showLoadingDialog(context);
      final result = await _api.uploadProof(
        postId: post.id,
        file: file,
        message: message.isNotEmpty ? message : null,
      );
      Helpers.hideLoadingDialog(context);

      if (result['success'] == true) {
        Helpers.showSnackBar(context, 'Proof uploaded successfully');
        _loadFeed();
      } else {
        Helpers.showSnackBar(context, result['message'] ?? 'Upload failed', isError: true);
      }
    } catch (e) {
      Helpers.hideLoadingDialog(context);
      // Queue for offline sync
      await _offline.queueAction(
        endpoint: 'proof_upload',
        payload: {
          'post_id': post.id,
          'file_path': file.path,
          'message': message,
        },
      );
      Helpers.showSnackBar(
        context,
        'Saved offline. Will sync when connected.',
      );
    }
  }

  Future<void> _setReminder(Post post) async {
    if (post.sessionDate == null || post.scheduleData?['start_time'] == null) return;

    final dateTime = DateTime.parse(
      '${post.sessionDate}T${post.scheduleData!['start_time']}',
    );
    final reminderTime = dateTime.subtract(
      const Duration(minutes: AppConstants.reminderMinutesBefore),
    );

    if (reminderTime.isBefore(DateTime.now())) {
      Helpers.showSnackBar(context, 'This session has already passed', isError: true);
      return;
    }

    await _notifications.scheduleTrainingReminder(
      id: post.id.hashCode,
      title: 'Training Reminder',
      body: '${post.displayTitle} starts in ${AppConstants.reminderMinutesBefore} minutes',
      scheduledDate: reminderTime,
    );

    Helpers.showSnackBar(context, 'Reminder set for ${Helpers.formatDateTime(reminderTime.toIso8601String())}');
  }

  Future<void> _showExcuseDialog(Post post) async {
    final explanationController = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Submit Excuse',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: explanationController,
                decoration: const InputDecoration(
                  labelText: 'Explanation *',
                  prefixIcon: Icon(Icons.edit_note),
                  hintText: 'Why will you miss this session?',
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    if (explanationController.text.trim().isEmpty) {
                      Helpers.showSnackBar(context, 'Explanation is required', isError: true);
                      return;
                    }
                    Navigator.pop(context);
                    await _submitExcuse(post, explanationController.text.trim());
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.warningColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text(
                    'Submit Excuse',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitExcuse(Post post, String explanation) async {
    try {
      Helpers.showLoadingDialog(context);
      final result = await _api.submitExcuse(
        postId: post.id,
        explanation: explanation,
      );
      Helpers.hideLoadingDialog(context);

      if (result['success'] == true) {
        Helpers.showSnackBar(context, 'Excuse submitted');
        _loadFeed();
      } else {
        Helpers.showSnackBar(context, result['message'] ?? 'Failed', isError: true);
      }
    } catch (e) {
      Helpers.hideLoadingDialog(context);
      await _offline.queueAction(
        endpoint: 'submit_excuse',
        payload: {
          'post_id': post.id,
          'explanation': explanation,
        },
      );
      Helpers.showSnackBar(
        context,
        'Saved offline. Will sync when connected.',
      );
    }
  }
}

class _WeeklyScheduleCard extends StatelessWidget {
  final Post post;

  const _WeeklyScheduleCard({required this.post});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppConstants.primaryColor.withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.repeat, size: 14, color: AppConstants.primaryColor),
                      SizedBox(width: 4),
                      Text(
                        'Weekly Schedule',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppConstants.primaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (post.skillLevelFilter != 'All')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      post.skillLevelFilter,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.orange,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (post.title != null)
              Text(
                post.title!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (post.description != null) ...[
              const SizedBox(height: 8),
              Text(
                post.description!,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.access_time, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  post.displayTime,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            if (post.dayIndicators != null) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: post.dayIndicators!.map((day) {
                  return Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: day.scheduled
                          ? AppConstants.scheduledDayColor
                          : AppConstants.unscheduledDayColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        day.day,
                        style: TextStyle(
                          color: day.scheduled ? Colors.white : Colors.grey,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  final Post post;
  final VoidCallback onUploadProof;
  final VoidCallback onSetReminder;
  final VoidCallback onSubmitExcuse;

  const _TrainingCard({
    required this.post,
    required this.onUploadProof,
    required this.onSetReminder,
    required this.onSubmitExcuse,
  });

  @override
  Widget build(BuildContext context) {
    final hasProof = post.myProof != null;
    final proofStatus = post.myProof?['status'] ?? 'pending';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppConstants.successColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event, size: 14, color: AppConstants.successColor),
                      SizedBox(width: 4),
                      Text(
                        'Training Session',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppConstants.successColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (post.skillLevelFilter != 'All')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      post.skillLevelFilter,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.orange,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (post.title != null)
              Text(
                post.title!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (post.description != null) ...[
              const SizedBox(height: 8),
              Text(
                post.description!,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  Helpers.formatDate(post.sessionDate),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.access_time, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  post.displayTime,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            if (post.dayIndicators != null) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: post.dayIndicators!.map((day) {
                  return Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: day.scheduled
                          ? AppConstants.scheduledDayColor
                          : AppConstants.unscheduledDayColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        day.day,
                        style: TextStyle(
                          color: day.scheduled ? Colors.white : Colors.grey,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),
            // Action Buttons
            if (hasProof) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Helpers.getStatusColor(proofStatus).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      proofStatus == 'approved' ? Icons.check_circle : Icons.hourglass_empty,
                      color: Helpers.getStatusColor(proofStatus),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Proof ${Helpers.getStatusLabel(proofStatus)}',
                      style: TextStyle(
                        color: Helpers.getStatusColor(proofStatus),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onUploadProof,
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: const Text('Upload Proof'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.successColor,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onSetReminder,
                      icon: const Icon(Icons.notifications_active_outlined, size: 18),
                      label: const Text('Set Reminder'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onSubmitExcuse,
                      icon: const Icon(Icons.help_outline, size: 18),
                      label: const Text('Excuse'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppConstants.warningColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

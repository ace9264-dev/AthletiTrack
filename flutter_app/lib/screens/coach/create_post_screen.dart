import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:athletitrack/blocs/post/post_bloc.dart';
import 'package:athletitrack/utils/constants.dart';
import 'package:athletitrack/utils/helpers.dart';

class CreatePostScreen extends StatefulWidget {
  final String teamId;

  const CreatePostScreen({super.key, required this.teamId});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _selectedType = 'announcement';
  String? _selectedDate;
  String? _startTime;
  String? _endTime;
  final List<int> _selectedDays = [];
  String _skillLevelFilter = 'All';

  bool _isLoading = false;
  bool _showOverwriteConfirm = false;

  final List<Map<String, dynamic>> _dayOptions = [
    {'label': 'Mon', 'value': 1},
    {'label': 'Tue', 'value': 2},
    {'label': 'Wed', 'value': 3},
    {'label': 'Thu', 'value': 4},
    {'label': 'Fri', 'value': 5},
    {'label': 'Sat', 'value': 6},
    {'label': 'Sun', 'value': 7},
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked.toIso8601String().split('T')[0];
      });
    }
  }

  Future<void> _selectTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        final timeStr = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
        if (isStart) {
          _startTime = timeStr;
        } else {
          _endTime = timeStr;
        }
      });
    }
  }

  void _createPost({bool confirmOverwrite = false}) {
    if (_formKey.currentState?.validate() ?? false) {
      // Validate type-specific fields
      if (_selectedType == 'one_time') {
        if (_selectedDate == null) {
          Helpers.showSnackBar(context, 'Please select a date', isError: true);
          return;
        }
        if (_startTime == null || _endTime == null) {
          Helpers.showSnackBar(context, 'Please select start and end times', isError: true);
          return;
        }
      }

      if (_selectedType == 'weekly') {
        if (_selectedDays.isEmpty) {
          Helpers.showSnackBar(context, 'Please select at least one day', isError: true);
          return;
        }
        if (_startTime == null || _endTime == null) {
          Helpers.showSnackBar(context, 'Please select start and end times', isError: true);
          return;
        }
      }

      context.read<PostBloc>().add(CreatePostRequested(
        teamId: widget.teamId,
        type: _selectedType,
        title: _titleController.text.trim().isNotEmpty
            ? _titleController.text.trim()
            : null,
        description: _descriptionController.text.trim().isNotEmpty
            ? _descriptionController.text.trim()
            : null,
        date: _selectedDate,
        startTime: _startTime,
        endTime: _endTime,
        daysOfWeek: _selectedDays.isNotEmpty ? _selectedDays : null,
        skillLevelFilter: _skillLevelFilter,
        confirmOverwrite: confirmOverwrite,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PostBloc(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Create Post'),
          elevation: 0,
        ),
        body: BlocListener<PostBloc, PostState>(
          listener: (context, state) {
            if (state is PostLoading) {
              setState(() => _isLoading = true);
            } else {
              setState(() => _isLoading = false);
            }

            if (state is PostOperationSuccess) {
              Helpers.showSnackBar(context, state.message);
              Navigator.pop(context);
            } else if (state is PostOverwriteRequired) {
              setState(() => _showOverwriteConfirm = true);
            } else if (state is PostError) {
              Helpers.showSnackBar(context, state.message, isError: true);
            }
          },
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Type Selection
                  const Text(
                    'Post Type',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'announcement',
                        label: Text('Announcement'),
                        icon: Icon(Icons.campaign_outlined),
                      ),
                      ButtonSegment(
                        value: 'one_time',
                        label: Text('One-Time'),
                        icon: Icon(Icons.event_outlined),
                      ),
                      ButtonSegment(
                        value: 'weekly',
                        label: Text('Weekly'),
                        icon: Icon(Icons.repeat_outlined),
                      ),
                    ],
                    selected: {_selectedType},
                    onSelectionChanged: (value) {
                      setState(() => _selectedType = value.first);
                    },
                  ),
                  const SizedBox(height: 24),

                  // Title
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Title (Optional)',
                      prefixIcon: Icon(Icons.title_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Description
                  TextFormField(
                    controller: _descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description (Optional)',
                      prefixIcon: Icon(Icons.description_outlined),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Type-specific fields
                  if (_selectedType == 'one_time') ...[
                    const Text(
                      'Session Details',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      leading: const Icon(Icons.calendar_today),
                      title: Text(_selectedDate ?? 'Select Date'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _selectDate,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ListTile(
                            leading: const Icon(Icons.access_time),
                            title: Text(_startTime ?? 'Start Time'),
                            onTap: () => _selectTime(true),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ListTile(
                            leading: const Icon(Icons.access_time),
                            title: Text(_endTime ?? 'End Time'),
                            onTap: () => _selectTime(false),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (_selectedType == 'weekly') ...[
                    const Text(
                      'Weekly Schedule',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _dayOptions.map((day) {
                        final isSelected = _selectedDays.contains(day['value']);
                        return FilterChip(
                          label: Text(day['label']),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedDays.add(day['value'] as int);
                              } else {
                                _selectedDays.remove(day['value']);
                              }
                            });
                          },
                          selectedColor: AppConstants.primaryColor.withOpacity(0.2),
                          checkmarkColor: AppConstants.primaryColor,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ListTile(
                            leading: const Icon(Icons.access_time),
                            title: Text(_startTime ?? 'Start Time'),
                            onTap: () => _selectTime(true),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ListTile(
                            leading: const Icon(Icons.access_time),
                            title: Text(_endTime ?? 'End Time'),
                            onTap: () => _selectTime(false),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_showOverwriteConfirm) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppConstants.warningColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppConstants.warningColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.warning, color: AppConstants.warningColor),
                                SizedBox(width: 8),
                                Text(
                                  'Overwrite Existing Schedule?',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppConstants.warningColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'A weekly schedule already exists for this team. Creating a new one will replace it.',
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                TextButton(
                                  onPressed: () {
                                    setState(() => _showOverwriteConfirm = false);
                                  },
                                  child: const Text('Cancel'),
                                ),
                                const Spacer(),
                                ElevatedButton(
                                  onPressed: () => _createPost(confirmOverwrite: true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppConstants.warningColor,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Overwrite'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 24),

                  // Skill Level Filter
                  const Text(
                    'Visible To',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _skillLevelFilter,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.filter_list_outlined),
                    ),
                    items: ['All', 'Beginner', 'Intermediate', 'Expert']
                        .map((level) => DropdownMenuItem(
                              value: level,
                              child: Text(level),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _skillLevelFilter = value);
                      }
                    },
                  ),

                  const SizedBox(height: 32),

                  // Submit Button
                  if (!_showOverwriteConfirm || _selectedType != 'weekly')
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : () => _createPost(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppConstants.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Create Post',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

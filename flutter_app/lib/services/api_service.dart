import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletitrack/utils/constants.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  late Dio _dio;
  String? _token;
  String? _csrfToken;

  void initialize() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (_token != null) {
          options.headers['Authorization'] = 'Bearer $_token';
        }
        if (_csrfToken != null) {
          options.headers['X-CSRF-Token'] = _csrfToken;
        }
        return handler.next(options);
      },
      onError: (error, handler) {
        if (error.response?.statusCode == 401) {
          // Token expired, clear and redirect to login
          clearToken();
        }
        return handler.next(error);
      },
    ));
  }

  Future<void> setToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    _generateCSRFToken();
  }

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    if (_token != null) {
      _generateCSRFToken();
    }
  }

  void clearToken() async {
    _token = null;
    _csrfToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
  }

  void _generateCSRFToken() {
    _csrfToken = DateTime.now().millisecondsSinceEpoch.toString() + 
                 (_token?.substring(0, 10) ?? '');
  }

  bool get isAuthenticated => _token != null;
  String? get token => _token;

  // Auth Endpoints
  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await _dio.post('/api/auth.php?action=register', data: {
      'full_name': fullName,
      'email': email,
      'password': password,
      'role': role,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> verifyOTP({
    required String email,
    required String otp,
    required String registrationToken,
  }) async {
    final response = await _dio.post('/api/auth.php?action=verify-otp', data: {
      'email': email,
      'otp': otp,
      'registration_token': registrationToken,
    });
    if (response.data['success'] == true && response.data['data']?['token'] != null) {
      await setToken(response.data['data']['token']);
    }
    return response.data;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post('/api/auth.php?action=login', data: {
      'email': email,
      'password': password,
    });
    if (response.data['success'] == true && response.data['data']?['token'] != null) {
      await setToken(response.data['data']['token']);
    }
    return response.data;
  }

  Future<Map<String, dynamic>> logout() async {
    final response = await _dio.post('/api/auth.php?action=logout');
    clearToken();
    return response.data;
  }

  Future<Map<String, dynamic>> resendOTP({
    required String email,
    required String registrationToken,
  }) async {
    final response = await _dio.post('/api/auth.php?action=resend-otp', data: {
      'email': email,
      'registration_token': registrationToken,
    });
    return response.data;
  }

  // Team Endpoints
  Future<Map<String, dynamic>> createTeam({
    required String name,
    String? description,
    String? category,
    String? logoUrl,
  }) async {
    final response = await _dio.post('/api/teams.php?action=create', data: {
      'name': name,
      'description': description,
      'category': category,
      'logo_url': logoUrl,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> getTeams() async {
    final response = await _dio.get('/api/teams.php?action=list');
    return response.data;
  }

  Future<Map<String, dynamic>> getTeamDetails(String teamId) async {
    final response = await _dio.get('/api/teams.php?action=details&team_id=$teamId');
    return response.data;
  }

  Future<Map<String, dynamic>> joinTeam(String teamCode) async {
    final response = await _dio.post('/api/teams.php?action=join', data: {
      'team_code': teamCode,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> getTeamMembers(String teamId) async {
    final response = await _dio.get('/api/teams.php?action=members&team_id=$teamId');
    return response.data;
  }

  Future<Map<String, dynamic>> getJoinRequests(String teamId) async {
    final response = await _dio.get('/api/teams.php?action=requests&team_id=$teamId');
    return response.data;
  }

  Future<Map<String, dynamic>> approveJoinRequest(String teamId, String requestId) async {
    final response = await _dio.post('/api/teams.php?action=approve&team_id=$teamId', data: {
      'request_id': requestId,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> rejectJoinRequest(String teamId, String requestId) async {
    final response = await _dio.post('/api/teams.php?action=reject&team_id=$teamId', data: {
      'request_id': requestId,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> updateSkillLevel(
    String teamId,
    String athleteId,
    String skillLevel,
  ) async {
    final response = await _dio.put('/api/teams.php?action=update-skill&team_id=$teamId', data: {
      'athlete_id': athleteId,
      'skill_level': skillLevel,
    });
    return response.data;
  }

  // Post Endpoints
  Future<Map<String, dynamic>> createPost({
    required String teamId,
    required String type,
    String? title,
    String? description,
    String? date,
    String? startTime,
    String? endTime,
    List<int>? daysOfWeek,
    String? skillLevelFilter,
    bool? confirmOverwrite,
  }) async {
    final data = {
      'team_id': teamId,
      'type': type,
      'title': title,
      'description': description,
      'skill_level_filter': skillLevelFilter ?? 'All',
    };

    if (type == 'one_time') {
      data['date'] = date;
      data['start_time'] = startTime;
      data['end_time'] = endTime;
    } else if (type == 'weekly') {
      data['days_of_week'] = daysOfWeek;
      data['start_time'] = startTime;
      data['end_time'] = endTime;
    }

    if (confirmOverwrite != null) {
      data['confirm_overwrite'] = confirmOverwrite;
    }

    final response = await _dio.post('/api/posts.php?action=create', data: data);
    return response.data;
  }

  Future<Map<String, dynamic>> getPosts(String teamId) async {
    final response = await _dio.get('/api/posts.php?action=list&team_id=$teamId');
    return response.data;
  }

  Future<Map<String, dynamic>> getAthleteFeed(String teamId) async {
    final response = await _dio.get('/api/posts.php?action=feed&team_id=$teamId');
    return response.data;
  }

  Future<Map<String, dynamic>> getPostDetails(String postId) async {
    final response = await _dio.get('/api/posts.php?action=details&post_id=$postId');
    return response.data;
  }

  Future<Map<String, dynamic>> deletePost(String postId) async {
    final response = await _dio.delete('/api/posts.php?action=delete&post_id=$postId');
    return response.data;
  }

  // Proof Endpoints
  Future<Map<String, dynamic>> uploadProof({
    required String postId,
    required File file,
    String? message,
  }) async {
    final formData = FormData.fromMap({
      'post_id': postId,
      'message': message ?? '',
      'proof_file': await MultipartFile.fromFile(file.path),
    });

    final response = await _dio.post('/api/proof.php?action=upload', data: formData);
    return response.data;
  }

  Future<Map<String, dynamic>> getProofs(String postId) async {
    final response = await _dio.get('/api/proof.php?action=list&post_id=$postId');
    return response.data;
  }

  Future<Map<String, dynamic>> approveProof(String proofId, {String? note}) async {
    final response = await _dio.post('/api/proof.php?action=approve', data: {
      'proof_id': proofId,
      'note': note,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> rejectProof(String proofId, {String? note}) async {
    final response = await _dio.post('/api/proof.php?action=reject', data: {
      'proof_id': proofId,
      'note': note,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> submitExcuse({
    required String postId,
    required String explanation,
    File? excuseFile,
  }) async {
    final formData = FormData.fromMap({
      'post_id': postId,
      'explanation': explanation,
      if (excuseFile != null)
        'excuse_file': await MultipartFile.fromFile(excuseFile.path),
    });

    final response = await _dio.post('/api/proof.php?action=excuse', data: formData);
    return response.data;
  }

  // Attendance Endpoints
  Future<Map<String, dynamic>> getAttendanceTable(String teamId) async {
    final response = await _dio.get('/api/proof.php?action=table&team_id=$teamId');
    return response.data;
  }

  Future<void> exportAttendance(String teamId) async {
    final response = await _dio.get(
      '/api/proof.php?action=export&team_id=$teamId',
      options: Options(responseType: ResponseType.bytes),
    );
    // Handle file download in UI layer
    return response.data;
  }

  // Calendar Endpoints
  Future<Map<String, dynamic>> getCalendarEvents({
    String? month,
    String? teamId,
  }) async {
    String url = '/api/calendar.php?action=events';
    if (month != null) url += '&month=$month';
    if (teamId != null) url += '&team_id=$teamId';

    final response = await _dio.get(url);
    return response.data;
  }

  // Sync Endpoints
  Future<Map<String, dynamic>> processSyncQueue(List<Map<String, dynamic>> jobs) async {
    final response = await _dio.post('/api/calendar.php?action=queue', data: {
      'jobs': jobs,
    });
    return response.data;
  }

  Future<Map<String, dynamic>> getSyncStatus() async {
    final response = await _dio.get('/api/calendar.php?action=status');
    return response.data;
  }

  // Profile Endpoints
  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/api/calendar.php?action=profile');
    return response.data;
  }

  Future<Map<String, dynamic>> updateProfile({String? fullName}) async {
    final response = await _dio.put('/api/calendar.php?action=profile', data: {
      'full_name': fullName,
    });
    return response.data;
  }
}

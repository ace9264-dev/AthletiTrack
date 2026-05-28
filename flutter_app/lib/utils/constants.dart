import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'AthletiTrack';

  // API Configuration
  //static const String apiBaseUrl = 'https://your-api.render.com';
  static const String apiBaseUrl = 'http://192.168.254.107:8000';
  static const int apiTimeoutSeconds = 30;

  // Colors
  static const Color primaryColor = Color(0xFF667EEA);
  static const Color secondaryColor = Color(0xFF764BA2);
  static const Color successColor = Color(0xFF4CAF50);
  static const Color errorColor = Color(0xFFF44336);
  static const Color warningColor = Color(0xFFFF9800);
  static const Color infoColor = Color(0xFF2196F3);

  // Attendance Colors
  static const Color presentColor = Color(0xFF4CAF50);
  static const Color absentColor = Color(0xFFF44336);
  static const Color excusedColor = Color(0xFFFF9800);

  // Day Indicator Colors
  static const Color scheduledDayColor = Color(0xFF4CAF50);
  static const Color unscheduledDayColor = Color(0xFFF44336);

  // Skill Levels
  static const List<String> skillLevels = [
    'Beginner',
    'Intermediate',
    'Expert'
  ];

  // File Upload
  static const int maxFileSizeMB = 10;
  static const List<String> allowedFileTypes = [
    'image/jpeg',
    'image/png',
    'video/mp4',
    'application/pdf',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  ];

  // Validation
  static const int minPasswordLength = 8;
  static const int otpLength = 6;
  static const int otpExpiryMinutes = 5;

  // UI
  static const double minTapTargetSize = 44.0;
  static const double cardBorderRadius = 12.0;
  static const double modalBorderRadius = 16.0;

  // Cache
  static const int cacheExpiryHours = 24;

  // Notifications
  static const int reminderMinutesBefore = 5;
}

class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String coachDashboard = '/coach/dashboard';
  static const String athleteDashboard = '/athlete/dashboard';
  static const String teamDetails = '/team/details';
  static const String createPost = '/post/create';
  static const String attendance = '/attendance';
  static const String calendar = '/calendar';
  static const String profile = '/profile';
}

class ErrorMessages {
  static const String networkError =
      'Network error. Please check your connection and try again.';
  static const String unknownError =
      'An unexpected error occurred. Please try again.';
  static const String invalidCredentials = 'Invalid email or password.';
  static const String sessionExpired =
      'Your session has expired. Please log in again.';
  static const String fileTooLarge = 'File is too large. Maximum size is 10MB.';
  static const String invalidFileType =
      'Invalid file type. Please upload an image, video, or document.';
}

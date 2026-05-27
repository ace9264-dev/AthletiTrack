# AthletiTrack - Athlete Training Monitoring System

**AthletiTrack** is a cross-platform athlete training monitoring application built for coaches and athletes. It enables remote training management, proof submission, attendance tracking, and team communication.

Developed by **LCB-Tech** for the Software Engineering course at **Eastern Visayas State University** (May 2026).

---

## Table of Contents

1. [Features](#features)
2. [Technology Stack](#technology-stack)
3. [Project Structure](#project-structure)
4. [Setup Instructions](#setup-instructions)
5. [Environment Variables](#environment-variables)
6. [Database Setup](#database-setup)
7. [API Deployment (Render.com)](#api-deployment-rendercom)
8. [Flutter App Deployment](#flutter-app-deployment)
9. [Security Configuration](#security-configuration)
10. [Testing](#testing)
11. [Troubleshooting](#troubleshooting)

---

## Features

### Coach Role
- **Team Management**: Create teams with auto-generated join codes
- **Training Sessions**: Schedule one-time or recurring weekly sessions
- **Announcements**: Post team-wide announcements
- **Proof Review**: Approve or reject athlete-submitted proof
- **Attendance Table**: Color-coded dynamic table (green=present, red=absent)
- **Excel Export**: Export attendance data to CSV/Excel
- **Calendar View**: Visual overview of all scheduled sessions
- **Skill Level Management**: Tag athletes as Beginner/Intermediate/Expert

### Athlete Role
- **Team Joining**: Join teams via unique 8-character codes
- **Training Feed**: View sessions filtered by skill level
- **Proof Upload**: Submit photos, videos, or documents with auto-timestamp
- **Excuse Submission**: Submit absence excuses with explanations
- **Reminders**: Set 5-minute pre-session local notifications
- **Offline Access**: View cached content when internet is unavailable
- **Sync Queue**: Automatic sync when connection is restored

---

## Technology Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| Frontend | Flutter (Dart) | Cross-platform UI (Android APK + Web) |
| Backend | PHP (vanilla, RESTful) | Business logic, authentication, email |
| Database | Supabase (PostgreSQL) | Persistent data, file storage |
| Storage | Supabase Storage | Uploaded proof files |
| Email | PHP Mailer + Gmail SMTP | OTP and notification emails |
| Hosting | Render.com | PHP API hosting |

---

## Project Structure

```
athletitrack/
├── backend/                    # PHP REST API
│   ├── api/                    # API endpoint handlers
│   │   ├── auth.php            # Authentication (register, login, OTP)
│   │   ├── teams.php           # Team management
│   │   ├── posts.php           # Posts & training sessions
│   │   ├── proof.php           # Proof upload & attendance
│   │   └── calendar.php        # Calendar & utilities
│   ├── config/
│   │   └── config.php          # Central configuration & Supabase client
│   ├── middleware/
│   │   ├── Auth.php            # JWT validation, rate limiting, CSRF
│   │   └── Audit.php           # Audit logging
│   ├── utils/
│   │   ├── Email.php           # PHP Mailer integration
│   │   ├── FileUpload.php      # File validation & malware scanning
│   │   └── Response.php        # Standardized API responses
│   ├── index.php               # API router
│   ├── composer.json           # PHP dependencies
│   ├── .htaccess               # Apache rewrite rules & security headers
│   └── .env.example            # Environment variable template
│
├── flutter_app/                # Flutter application
│   ├── lib/
│   │   ├── main.dart           # App entry point
│   │   ├── models/             # Data models (User, Team, Post, Attendance)
│   │   ├── screens/            # UI screens
│   │   │   ├── auth/           # Login, Register, OTP
│   │   │   ├── coach/          # Coach dashboard, team management
│   │   │   └── athlete/        # Athlete dashboard, feed
│   │   ├── blocs/              # BLoC state management
│   │   ├── services/           # API, auth, offline sync, notifications
│   │   ├── widgets/            # Reusable widgets
│   │   └── utils/              # Constants & helpers
│   ├── pubspec.yaml            # Flutter dependencies
│   ├── android/                # Android configuration
│   └── web/                    # Web build configuration
│
├── database/
│   └── migration_001_initial.sql  # Complete database schema
│
└── README.md                   # This file
```

---

## Setup Instructions

### Prerequisites
- PHP 8.0+ with Composer
- Flutter SDK 3.0+
- Supabase account (free tier)
- Gmail account (for SMTP)
- Render.com account (for hosting)

### Step 1: Clone and Configure

```bash
git clone <repository-url>
cd athletitrack
```

### Step 2: Backend Setup

```bash
cd backend
composer install
cp .env.example .env
```

Edit `.env` with your credentials (see [Environment Variables](#environment-variables)).

### Step 3: Database Setup

1. Create a new Supabase project
2. Go to the SQL Editor
3. Run the contents of `database/migration_001_initial.sql`
4. Enable Row Level Security (RLS) policies via Supabase dashboard
5. Create storage buckets: `proof-files`, `excuse-files`

### Step 4: Flutter Setup

```bash
cd flutter_app
flutter pub get
```

Update `lib/utils/constants.dart` with your API URL:
```dart
static const String apiBaseUrl = 'https://your-api.render.com';
```

### Step 5: Run Locally

**Backend:**
```bash
cd backend
php -S localhost:8000
```

**Flutter:**
```bash
cd flutter_app
flutter run
```

---

## Environment Variables

### Backend (.env)

```env
# Database
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_KEY=your-supabase-service-role-key
SUPABASE_JWT_SECRET=your-supabase-jwt-secret

# Email (Gmail SMTP)
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USERNAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password
SMTP_FROM_NAME=AthletiTrack
SMTP_FROM_EMAIL=noreply@athletitrack.com

# JWT
JWT_SECRET=your-super-secret-jwt-key-min-32-chars-long
JWT_EXPIRY_HOURS=24

# Security
BCRYPT_COST=12
CSRF_TOKEN_SECRET=your-csrf-secret-key
RATE_LIMIT_REQUESTS=100
RATE_LIMIT_WINDOW=3600

# File Upload
MAX_FILE_SIZE=10485760
ALLOWED_MIME_TYPES=image/jpeg,image/png,video/mp4,application/pdf,application/msword,application/vnd.openxmlformats-officedocument.wordprocessingml.document

# ClamAV (optional)
CLAMAV_SOCKET=/var/run/clamav/clamd.ctl

# App
APP_ENV=production
APP_DEBUG=false
APP_URL=https://your-api.render.com
CORS_ALLOWED_ORIGINS=https://your-app.web.app,https://your-app.firebaseapp.com
```

### Gmail App Password Setup
1. Go to Google Account Settings → Security
2. Enable 2-Factor Authentication
3. Generate an App Password for "Mail"
4. Use this password in `SMTP_PASSWORD`

---

## Database Setup

### Tables Created
1. `users` - Coaches and athletes
2. `teams` - Teams with auto-generated codes
3. `team_members` - Approved athletes with skill levels
4. `join_requests` - Pending join requests
5. `posts` - Announcements, one-time sessions, weekly schedules
6. `training_proof` - Athlete-submitted proof files
7. `attendance_records` - Auto-generated attendance tracking
8. `excuses` - Absence excuse submissions
9. `audit_logs` - Security and action logging
10. `otp_codes` - OTP storage with rate limiting
11. `sync_tracking` - Offline sync idempotency
12. `offline_queue` - Server-side sync backup

### Indexes
- Email, role, team code lookups
- Foreign key relationships
- Date-based queries for attendance
- Full-text search optimization

---

## API Deployment (Render.com)

### 1. Create Web Service
1. Log in to [Render.com](https://render.com)
2. Click "New +" → "Web Service"
3. Connect your GitHub repository
4. Select the `backend` directory as root

### 2. Configuration
- **Runtime**: PHP
- **Build Command**: `composer install`
- **Start Command**: `php -S 0.0.0.0:$PORT -t .`
- **Environment**: Add all variables from `.env`

### 3. Custom Domain (Optional)
- Add custom domain in Render dashboard
- Update `APP_URL` and `CORS_ALLOWED_ORIGINS`

### 4. Verify Deployment
```bash
curl https://your-api.render.com/api/auth.php?action=register
```

---

## Flutter App Deployment

### Android APK
```bash
cd flutter_app
flutter build apk --release
```
APK located at: `build/app/outputs/flutter-apk/app-release.apk`

### Web Build
```bash
flutter build web --release
```
Deploy `build/web` to Firebase Hosting, Netlify, or GitHub Pages.

### Environment-Specific Builds
```bash
# Development
flutter run --debug

# Staging
flutter run --profile

# Production
flutter build apk --release
flutter build web --release
```

---

## Security Configuration

### Implemented Security Measures

1. **Password Hashing**: bcrypt with cost factor ≥12
2. **JWT Authentication**: Cryptographically signed tokens with 24h expiry
3. **OTP Rate Limiting**: 3 attempts → 10-minute cooldown
4. **CSRF Protection**: Token validation on state-changing endpoints
5. **File Upload Security**:
   - MIME type validation (magic bytes check)
   - ClamAV malware scanning (optional)
   - 10MB size limit
   - Image compression
6. **Audit Logging**: All sensitive actions logged with IP and timestamp
7. **CORS**: Strict origin validation
8. **Security Headers**: X-Frame-Options, HSTS, XSS Protection
9. **HTTPS**: TLS 1.3 enforced

### Security Testing Checklist
- [ ] OTP brute-force protection
- [ ] Role-based access control
- [ ] SQL injection prevention (parameterized queries)
- [ ] XSS prevention (output encoding)
- [ ] File upload restrictions
- [ ] Session hijacking prevention
- [ ] Audit log completeness

---

## Testing

### Backend Testing (PHPUnit)
```bash
cd backend
vendor/bin/phpunit
```

### Flutter Testing
```bash
cd flutter_app
flutter test
```

### Integration Testing
- End-to-end registration flow
- Proof upload and approval
- Offline sync restoration
- Calendar event generation

### Load Testing (Apache JMeter/k6)
- 500 concurrent users
- Dashboard load <3s
- Attendance table render <5s

---

## Troubleshooting

### Common Issues

**Issue**: OTP emails not sending
- **Solution**: Verify Gmail app password and SMTP settings
- Check spam folders
- Verify `SMTP_PASSWORD` is an app password, not account password

**Issue**: File uploads failing
- **Solution**: Check Supabase Storage bucket permissions
- Verify `SUPABASE_KEY` has storage access
- Check file size < 10MB

**Issue**: CORS errors
- **Solution**: Update `CORS_ALLOWED_ORIGINS` with exact frontend URL
- Include protocol (https://)

**Issue**: Offline sync not working
- **Solution**: Verify Hive initialization in `main.dart`
- Check connectivity listener is active

**Issue**: Calendar not showing events
- **Solution**: Verify `table_calendar` dependency
- Check date parsing format

### Performance Optimization
- Enable Supabase connection pooling
- Use backend caching for frequently accessed data
- Compress images before upload
- Paginate large attendance tables

---

## API Endpoints Reference

### Authentication
| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/auth.php?action=register` | POST | Register new user |
| `/api/auth.php?action=verify-otp` | POST | Verify OTP code |
| `/api/auth.php?action=login` | POST | Login with credentials |
| `/api/auth.php?action=logout` | POST | Invalidate session |
| `/api/auth.php?action=resend-otp` | POST | Resend OTP |

### Teams
| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/teams.php?action=create` | POST | Create team |
| `/api/teams.php?action=list` | GET | List teams |
| `/api/teams.php?action=join` | POST | Join team via code |
| `/api/teams.php?action=approve` | POST | Approve join request |
| `/api/teams.php?action=reject` | POST | Reject join request |

### Posts
| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/posts.php?action=create` | POST | Create post/session |
| `/api/posts.php?action=list` | GET | List posts |
| `/api/posts.php?action=feed` | GET | Athlete feed |
| `/api/posts.php?action=delete` | DELETE | Delete post |

### Proof & Attendance
| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/proof.php?action=upload` | POST | Upload proof |
| `/api/proof.php?action=approve` | POST | Approve proof |
| `/api/proof.php?action=reject` | POST | Reject proof |
| `/api/proof.php?action=excuse` | POST | Submit excuse |
| `/api/proof.php?action=table` | GET | Attendance table |
| `/api/proof.php?action=export` | GET | Export to Excel |

---

## License

This project is developed for educational purposes at Eastern Visayas State University.

## Contact

**LCB-Tech** - Bachelor of Science in Information Technology  
Eastern Visayas State University  
Software Engineering Course - May 2026

---

## Acknowledgments

- Interview respondents from University of Santo Tomas and Philippine National Taekwondo Team
- Google Classroom (feature reference model)
- Flutter, Supabase, and PHP Mailer communities

<?php
/**
 * Authentication API Endpoints
 * POST /api/auth/register - Register new user (coach/athlete)
 * POST /api/auth/verify-otp - Verify OTP code
 * POST /api/auth/login - Login with email/password
 * POST /api/auth/logout - Invalidate session
 * POST /api/auth/resend-otp - Resend OTP
 */

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../middleware/Auth.php';
require_once __DIR__ . '/../middleware/Audit.php';
require_once __DIR__ . '/../utils/Email.php';
require_once __DIR__ . '/../utils/Response.php';

$method = $_SERVER['REQUEST_METHOD'];
$endpoint = $_GET['action'] ?? '';

// Rate limiting for auth endpoints
$ip = $_SERVER['REMOTE_ADDR'] ?? 'unknown';
RateLimiter::check($ip, 10, 300);

try {
    switch ($endpoint) {
        case 'register':
            handleRegister();
            break;
        case 'verify-otp':
            handleVerifyOTP();
            break;
        case 'login':
            handleLogin();
            break;
        case 'logout':
            handleLogout();
            break;
        case 'resend-otp':
            handleResendOTP();
            break;
        default:
            Response::error('Invalid endpoint', 'ERR_API_001', 404);
    }
} catch (Exception $e) {
    error_log("AUTH_ERROR: " . $e->getMessage());
    Response::error('An error occurred', 'ERR_INTERNAL_001', 500, Config::isDebug() ? $e->getMessage() : null);
}

/**
 * Handle user registration
 */
function handleRegister() {
    $input = json_decode(file_get_contents('php://input'), true);

    // Validation
    $errors = [];
    if (empty($input['full_name']) || strlen($input['full_name']) < 2) {
        $errors['full_name'] = 'Full name is required (min 2 characters)';
    }
    if (empty($input['email']) || !filter_var($input['email'], FILTER_VALIDATE_EMAIL)) {
        $errors['email'] = 'Valid email is required';
    }
    if (empty($input['password']) || strlen($input['password']) < 8) {
        $errors['password'] = 'Password must be at least 8 characters';
    }
    if (empty($input['role']) || !in_array($input['role'], ['coach', 'athlete'])) {
        $errors['role'] = 'Role must be coach or athlete';
    }

    if (!empty($errors)) {
        Response::validationError($errors);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Check if email already exists
    $existing = $supabase->select('users', 'id', ['email' => strtolower($input['email'])]);
    if (!empty($existing)) {
        Response::error('Email already registered', 'ERR_AUTH_004', 409);
        return;
    }

    // Generate OTP
    $otp = str_pad(random_int(100000, 999999), 6, '0', STR_PAD_LEFT);
    $otpHash = password_hash($otp, PASSWORD_BCRYPT, ['cost' => 10]);

    // Store OTP
    $supabase->insert('otp_codes', [
        'email' => strtolower($input['email']),
        'otp_hash' => $otpHash,
        'expires_at' => date('c', strtotime('+5 minutes'))
    ]);

    // Send OTP email
    $emailSent = Email::sendOTP($input['email'], $otp, $input['full_name']);

    if (!$emailSent) {
        Response::error('Failed to send verification email. Please try again.', 'ERR_EMAIL_001', 500);
        return;
    }

    // Temporarily store registration data (in production, use Redis or session)
    // For now, we return a registration token that must be included with OTP verification
    $regToken = bin2hex(random_bytes(32));

    // Store pending registration in a temporary way
    // In production, use Redis or encrypted cookie
    $pendingReg = [
        'token' => $regToken,
        'full_name' => $input['full_name'],
        'email' => strtolower($input['email']),
        'password_hash' => Auth::hashPassword($input['password']),
        'role' => $input['role'],
        'expires' => time() + 600
    ];

    // Store in database temporarily
    $supabase->insert('otp_codes', [
        'email' => $input['email'] . '_reg_' . $regToken,
        'otp_hash' => json_encode($pendingReg),
        'expires_at' => date('c', strtotime('+10 minutes'))
    ]);

    Audit::log('user_register_initiated', null, ['email' => $input['email']]);

    Response::success([
        'registration_token' => $regToken,
        'message' => 'OTP sent to your email. Please verify within 5 minutes.'
    ], 'Verification code sent');
}

/**
 * Handle OTP verification
 */
function handleVerifyOTP() {
    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['email']) || empty($input['otp']) || empty($input['registration_token'])) {
        Response::validationError([
            'email' => 'Email is required',
            'otp' => 'OTP is required',
            'registration_token' => 'Registration token is required'
        ]);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Find OTP record
    $otpRecords = $supabase->select('otp_codes', '*', [
        'email' => $input['email']
    ], 'created_at.desc', 1);

    if (empty($otpRecords)) {
        Response::error('OTP not found or expired', 'ERR_OTP_001', 400);
        return;
    }

    $otpRecord = $otpRecords[0];

    // Check expiry
    if (strtotime($otpRecord['expires_at']) < time()) {
        Response::error('OTP has expired. Please request a new one.', 'ERR_OTP_002', 400);
        return;
    }

    // Check attempts
    if ($otpRecord['attempts'] >= 3) {
        Response::error('Too many failed attempts. Please wait 10 minutes.', 'ERR_OTP_003', 429);
        return;
    }

    // Verify OTP
    if (!password_verify($input['otp'], $otpRecord['otp_hash'])) {
        // Increment attempts
        $supabase->update('otp_codes', ['attempts' => $otpRecord['attempts'] + 1], ['id' => $otpRecord['id']]);

        $remaining = 3 - ($otpRecord['attempts'] + 1);
        Response::error("Invalid OTP. $remaining attempts remaining.", 'ERR_OTP_004', 400);
        return;
    }

    // Get pending registration
    $pendingRecords = $supabase->select('otp_codes', '*', [
        'email' => $input['email'] . '_reg_' . $input['registration_token']
    ]);

    if (empty($pendingRecords)) {
        Response::error('Registration session expired. Please start again.', 'ERR_REG_001', 400);
        return;
    }

    $pendingReg = json_decode($pendingRecords[0]['otp_hash'], true);

    if ($pendingReg['expires'] < time()) {
        Response::error('Registration session expired. Please start again.', 'ERR_REG_002', 400);
        return;
    }

    // Create user
    $userData = [
        'full_name' => $pendingReg['full_name'],
        'email' => $pendingReg['email'],
        'password_hash' => $pendingReg['password_hash'],
        'role' => $pendingReg['role']
    ];

    $newUser = $supabase->insert('users', $userData);

    if (empty($newUser)) {
        Response::error('Failed to create account', 'ERR_REG_003', 500);
        return;
    }

    $user = $newUser[0];

    // Clean up OTP records
    $supabase->delete('otp_codes', ['email' => $input['email']]);
    $supabase->delete('otp_codes', ['email' => $input['email'] . '_reg_' . $input['registration_token']]);

    // Generate JWT and auto-login
    $token = Auth::generateToken($user['id'], $user['role'], $user['email']);

    Audit::log('user_register_complete', $user['id'], ['email' => $user['email']]);

    Response::success([
        'token' => $token,
        'user' => [
            'id' => $user['id'],
            'full_name' => $user['full_name'],
            'email' => $user['email'],
            'role' => $user['role']
        ]
    ], 'Account created successfully');
}

/**
 * Handle user login
 */
function handleLogin() {
    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['email']) || empty($input['password'])) {
        Response::validationError([
            'email' => 'Email is required',
            'password' => 'Password is required'
        ]);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Find user
    $users = $supabase->select('users', '*', ['email' => strtolower($input['email'])]);

    if (empty($users)) {
        Response::error('Invalid credentials', 'ERR_AUTH_005', 401);
        return;
    }

    $user = $users[0];

    // Verify password
    if (!Auth::verifyPassword($input['password'], $user['password_hash'])) {
        Response::error('Invalid credentials', 'ERR_AUTH_005', 401);
        return;
    }

    // Generate JWT
    $token = Auth::generateToken($user['id'], $user['role'], $user['email']);

    Audit::log('user_login', $user['id'], ['ip' => $_SERVER['REMOTE_ADDR'] ?? 'unknown']);

    Response::success([
        'token' => $token,
        'user' => [
            'id' => $user['id'],
            'full_name' => $user['full_name'],
            'email' => $user['email'],
            'role' => $user['role']
        ]
    ], 'Login successful');
}

/**
 * Handle logout
 */
function handleLogout() {
    try {
        $user = Auth::validateToken();
        Audit::log('user_logout', $user['id']);
        Response::success(null, 'Logout successful');
    } catch (Exception $e) {
        Response::error('Session invalid', 'ERR_AUTH_006', 401);
    }
}

/**
 * Handle OTP resend
 */
function handleResendOTP() {
    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['email']) || empty($input['registration_token'])) {
        Response::validationError(['email' => 'Email and registration token are required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Check cooldown (prevent spam)
    $recentOtps = $supabase->select('otp_codes', '*', [
        'email' => $input['email']
    ], 'created_at.desc', 1);

    if (!empty($recentOtps)) {
        $lastOtp = $recentOtps[0];
        $timeSinceLast = time() - strtotime($lastOtp['created_at']);
        if ($timeSinceLast < 60) {
            Response::error('Please wait before requesting a new code', 'ERR_OTP_005', 429);
            return;
        }
    }

    // Generate new OTP
    $otp = str_pad(random_int(100000, 999999), 6, '0', STR_PAD_LEFT);
    $otpHash = password_hash($otp, PASSWORD_BCRYPT, ['cost' => 10]);

    // Update or create OTP record
    if (!empty($recentOtps)) {
        $supabase->update('otp_codes', [
            'otp_hash' => $otpHash,
            'attempts' => 0,
            'expires_at' => date('c', strtotime('+5 minutes'))
        ], ['id' => $recentOtps[0]['id']]);
    } else {
        $supabase->insert('otp_codes', [
            'email' => $input['email'],
            'otp_hash' => $otpHash,
            'expires_at' => date('c', strtotime('+5 minutes'))
        ]);
    }

    // Send email
    $emailSent = Email::sendOTP($input['email'], $otp);

    if (!$emailSent) {
        Response::error('Failed to send email', 'ERR_EMAIL_002', 500);
        return;
    }

    Response::success(null, 'New verification code sent');
}

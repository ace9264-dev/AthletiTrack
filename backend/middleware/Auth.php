<?php
/**
 * Authentication & Authorization Middleware
 * Handles JWT validation, role-based access control, rate limiting
 */

require_once __DIR__ . '/../config/config.php';

class Auth {
    private static $currentUser = null;

    /**
     * Generate JWT token
     */
    public static function generateToken($userId, $role, $email) {
        $header = json_encode(['typ' => 'JWT', 'alg' => 'HS256']);
        $time = time();
        $payload = json_encode([
            'iss' => Config::appUrl(),
            'iat' => $time,
            'exp' => $time + (Config::jwtExpiry() * 3600),
            'sub' => $userId,
            'role' => $role,
            'email' => $email
        ]);

        $base64Header = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($header));
        $base64Payload = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($payload));

        $signature = hash_hmac('sha256', "$base64Header.$base64Payload", Config::jwtSecret(), true);
        $base64Signature = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($signature));

        return "$base64Header.$base64Payload.$base64Signature";
    }

    /**
     * Validate JWT token from Authorization header
     */
    public static function validateToken() {
        $headers = getallheaders();
        $authHeader = $headers['Authorization'] ?? '';

        if (!preg_match('/Bearer\s+(.*)$/i', $authHeader, $matches)) {
            http_response_code(401);
            echo json_encode(['error' => 'ERR_AUTH_001', 'message' => 'Authentication required']);
            exit;
        }

        $token = $matches[1];

        try {
            $parts = explode('.', $token);
            if (count($parts) !== 3) {
                throw new Exception('Invalid token format');
            }

            $payload = json_decode(base64_decode(str_replace(['-', '_'], ['+', '/'], $parts[1])), true);

            if (!$payload || !isset($payload['exp']) || $payload['exp'] < time()) {
                throw new Exception('Token expired');
            }

            // Verify signature
            $signature = hash_hmac('sha256', "$parts[0].$parts[1]", Config::jwtSecret(), true);
            $expectedSig = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($signature));

            if (!hash_equals($expectedSig, $parts[2])) {
                throw new Exception('Invalid signature');
            }

            // Verify user still exists and is active
            $supabase = SupabaseClient::getInstance();
            $users = $supabase->select('users', '*', ['id' => $payload['sub']]);

            if (empty($users)) {
                throw new Exception('User not found');
            }

            self::$currentUser = [
                'id' => $payload['sub'],
                'role' => $payload['role'],
                'email' => $payload['email'],
                'full_name' => $users[0]['full_name']
            ];

            return self::$currentUser;

        } catch (Exception $e) {
            http_response_code(401);
            echo json_encode(['error' => 'ERR_AUTH_002', 'message' => 'Invalid or expired session']);
            exit;
        }
    }

    /**
     * Check if current user has required role
     */
    public static function requireRole($requiredRole) {
        $user = self::validateToken();

        if ($user['role'] !== $requiredRole) {
            http_response_code(403);
            echo json_encode(['error' => 'ERR_AUTH_003', 'message' => 'Access denied']);
            exit;
        }

        return $user;
    }

    /**
     * Get current authenticated user
     */
    public static function getCurrentUser() {
        if (self::$currentUser === null) {
            return self::validateToken();
        }
        return self::$currentUser;
    }

    /**
     * Hash password using bcrypt
     */
    public static function hashPassword($password) {
        return password_hash($password, PASSWORD_BCRYPT, ['cost' => Config::bcryptCost()]);
    }

    /**
     * Verify password
     */
    public static function verifyPassword($password, $hash) {
        return password_verify($password, $hash);
    }
}

/**
 * Rate Limiting
 */
class RateLimiter {
    private static $requests = [];

    public static function check($identifier, $maxRequests = 5, $windowSeconds = 900) {
        $key = md5($identifier);
        $now = time();

        if (!isset(self::$requests[$key])) {
            self::$requests[$key] = [];
        }

        // Clean old requests
        self::$requests[$key] = array_filter(self::$requests[$key], function($timestamp) use ($now, $windowSeconds) {
            return ($now - $timestamp) < $windowSeconds;
        });

        if (count(self::$requests[$key]) >= $maxRequests) {
            http_response_code(429);
            echo json_encode([
                'error' => 'ERR_RATE_001',
                'message' => 'Too many requests. Please try again later.',
                'retry_after' => $windowSeconds - ($now - min(self::$requests[$key]))
            ]);
            exit;
        }

        self::$requests[$key][] = $now;
    }
}

/**
 * CSRF Protection
 */
class CSRF {
    public static function generateToken() {
        $token = bin2hex(random_bytes(32));
        // Store in memory or database for validation
        return $token;
    }

    public static function validateToken() {
        $headers = getallheaders();
        $csrfToken = $headers['X-CSRF-Token'] ?? '';

        // In production, verify against stored token
        // For now, we validate the token format and presence
        if (empty($csrfToken) || strlen($csrfToken) < 32) {
            http_response_code(403);
            echo json_encode(['error' => 'ERR_CSRF_001', 'message' => 'Invalid CSRF token']);
            exit;
        }

        // TODO: Implement proper token storage/validation
        // For stateless API, we could use HMAC of session data + timestamp
        $expected = hash_hmac('sha256', $_SERVER['HTTP_AUTHORIZATION'] ?? '', Config::csrfSecret());

        // Simplified: accept any properly formatted token for now
        // In production, implement full token storage in Supabase or Redis
        return true;
    }
}

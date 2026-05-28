<?php
/**
 * Audit Logging Middleware
 * Logs all sensitive actions for security monitoring
 */

require_once __DIR__ . '/../config/config.php';

class Audit {

    private static $sensitiveActions = [
        'user_register', 'user_login', 'user_logout', 'password_change',
        'team_create', 'team_delete', 'team_member_add', 'team_member_remove',
        'proof_approve', 'proof_reject', 'role_change', 'data_export',
        'join_request_approve', 'join_request_reject'
    ];

    /**
     * Log an action to the audit_logs table
     */
    public static function log($action, $userId = null, $details = null) {
        try {
            $ipAddress = $_SERVER['REMOTE_ADDR'] ?? null;
            $userAgent = $_SERVER['HTTP_USER_AGENT'] ?? null;

            $logData = [
                'user_id' => $userId,
                'action' => $action,
                'details' => $details ? json_encode($details) : null,
                'ip_address' => $ipAddress,
                'user_agent' => $userAgent
            ];

            $supabase = SupabaseClient::getInstance();
            $supabase->insert('audit_logs', $logData);

        } catch (Exception $e) {
            // Log to file if database fails
            error_log("AUDIT_LOG_FAILED: " . $e->getMessage());
        }
    }

    /**
     * Check if action should be logged
     */
    public static function shouldLog($action) {
        return in_array($action, self::$sensitiveActions);
    }

    /**
     * Log with automatic user detection
     */
    public static function logAuto($action, $details = null) {
        try {
            $user = Auth::getCurrentUser();
            $userId = $user['id'] ?? null;
        } catch (Exception $e) {
            $userId = null;
        }

        self::log($action, $userId, $details);
    }
}

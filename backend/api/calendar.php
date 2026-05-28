<?php
/**
 * Calendar, Sync, and Utility API Endpoints
 * GET /api/calendar/events - Get calendar events
 * POST /api/sync/queue - Process offline sync queue
 * GET /api/sync/status - Check sync status
 * GET /api/user/profile - Get user profile
 * PUT /api/user/profile - Update profile
 */

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../middleware/Auth.php';
require_once __DIR__ . '/../middleware/Audit.php';
require_once __DIR__ . '/../utils/Response.php';

$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';

try {
    switch ($action) {
        case 'events':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleCalendarEvents();
            break;
        case 'queue':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleSyncQueue();
            break;
        case 'status':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleSyncStatus();
            break;
        case 'profile':
            if ($method === 'GET') {
                handleGetProfile();
            } elseif ($method === 'PUT') {
                handleUpdateProfile();
            } else {
                Response::error('Method not allowed', 'ERR_API_002', 405);
            }
            break;
        default:
            Response::error('Invalid endpoint', 'ERR_API_001', 404);
    }
} catch (Exception $e) {
    error_log("UTILS_ERROR: " . $e->getMessage());
    Response::error('An error occurred', 'ERR_INTERNAL_001', 500, Config::isDebug() ? $e->getMessage() : null);
}

/**
 * Get calendar events for coach
 */
function handleCalendarEvents() {
    $user = Auth::validateToken();
    $supabase = SupabaseClient::getInstance();

    $month = $_GET['month'] ?? date('Y-m');
    $teamFilter = $_GET['team_id'] ?? null;

    $events = [];

    if ($user['role'] === 'coach') {
        // Get coach's teams
        $teams = $supabase->select('teams', '*', ['coach_id' => $user['id']]);
    } else {
        // Get athlete's teams
        $memberships = $supabase->select('team_members', 'team_id', ['user_id' => $user['id']]);
        $teams = [];
        foreach ($memberships as $membership) {
            $teamData = $supabase->select('teams', '*', ['id' => $membership['team_id']]);
            if (!empty($teamData)) {
                $teams[] = $teamData[0];
            }
        }
    }

    foreach ($teams as $team) {
        if ($teamFilter && $team['id'] !== $teamFilter) {
            continue;
        }

        // Get posts for this team
        $posts = $supabase->select('posts', '*', ['team_id' => $team['id']]);

        foreach ($posts as $post) {
            $scheduleData = json_decode($post['schedule_data'] ?? '{}', true);

            if ($post['type'] === 'one_time') {
                $events[] = [
                    'id' => $post['id'],
                    'team_id' => $team['id'],
                    'team_name' => $team['name'],
                    'type' => 'one_time',
                    'title' => $post['title'] ?? 'Training',
                    'date' => $scheduleData['date'] ?? '',
                    'start_time' => $scheduleData['start_time'] ?? '',
                    'end_time' => $scheduleData['end_time'] ?? '',
                    'description' => $post['description'],
                    'color' => '#4CAF50'
                ];
            } elseif ($post['type'] === 'weekly') {
                $daysOfWeek = $scheduleData['days_of_week'] ?? [];

                // Generate occurrences for the requested month
                $startDate = new DateTime($month . '-01');
                $endDate = clone $startDate;
                $endDate->modify('last day of this month');

                $interval = new DateInterval('P1D');
                $period = new DatePeriod($startDate, $interval, $endDate->modify('+1 day'));

                foreach ($period as $date) {
                    $dayOfWeek = (int)$date->format('N');
                    if (in_array($dayOfWeek, $daysOfWeek)) {
                        $events[] = [
                            'id' => $post['id'] . '_' . $date->format('Y-m-d'),
                            'post_id' => $post['id'],
                            'team_id' => $team['id'],
                            'team_name' => $team['name'],
                            'type' => 'weekly',
                            'title' => $post['title'] ?? 'Weekly Training',
                            'date' => $date->format('Y-m-d'),
                            'start_time' => $scheduleData['start_time'] ?? '',
                            'end_time' => $scheduleData['end_time'] ?? '',
                            'description' => $post['description'],
                            'color' => '#2196F3'
                        ];
                    }
                }
            }
        }
    }

    // Sort by date
    usort($events, function($a, $b) {
        return strcmp($a['date'] . $a['start_time'], $b['date'] . $b['start_time']);
    });

    Response::success($events, 'Calendar events retrieved');
}

/**
 * Process offline sync queue
 */
function handleSyncQueue() {
    $user = Auth::validateToken();
    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['jobs']) || !is_array($input['jobs'])) {
        Response::validationError(['jobs' => 'Jobs array is required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();
    $results = [];

    foreach ($input['jobs'] as $job) {
        $clientJobId = $job['client_job_id'] ?? uniqid();

        // Check idempotency
        $existing = $supabase->select('sync_tracking', '*', ['client_id' => $clientJobId]);

        if (!empty($existing)) {
            $results[] = [
                'client_job_id' => $clientJobId,
                'status' => 'skipped',
                'message' => 'Already processed'
            ];
            continue;
        }

        // Process based on endpoint
        try {
            $success = processSyncJob($job, $user['id']);

            if ($success) {
                // Mark as processed
                $supabase->insert('sync_tracking', [
                    'client_id' => $clientJobId,
                    'user_id' => $user['id'],
                    'action' => $job['endpoint'] ?? 'unknown'
                ]);

                $results[] = [
                    'client_job_id' => $clientJobId,
                    'status' => 'success'
                ];
            } else {
                $results[] = [
                    'client_job_id' => $clientJobId,
                    'status' => 'failed',
                    'message' => 'Processing failed'
                ];
            }
        } catch (Exception $e) {
            $results[] = [
                'client_job_id' => $clientJobId,
                'status' => 'failed',
                'message' => $e->getMessage()
            ];
        }
    }

    Response::success($results, 'Sync processed');
}

/**
 * Process individual sync job
 */
function processSyncJob($job, $userId) {
    $endpoint = $job['endpoint'] ?? '';
    $payload = $job['payload'] ?? [];
    $supabase = SupabaseClient::getInstance();

    switch ($endpoint) {
        case 'proof_upload':
            // Handle offline proof upload
            // In production, this would process the queued file
            return true;

        case 'mark_done':
            // Mark session as done
            if (!empty($payload['post_id'])) {
                $supabase->insert('training_proof', [
                    'post_id' => $payload['post_id'],
                    'user_id' => $userId,
                    'file_url' => '',
                    'file_type' => 'text',
                    'message' => 'Marked as done (offline)',
                    'status' => 'pending'
                ]);
                return true;
            }
            return false;

        case 'submit_excuse':
            // Submit excuse
            if (!empty($payload['post_id']) && !empty($payload['explanation'])) {
                $supabase->insert('excuses', [
                    'user_id' => $userId,
                    'post_id' => $payload['post_id'],
                    'explanation' => $payload['explanation']
                ]);
                return true;
            }
            return false;

        default:
            return false;
    }
}

/**
 * Get sync status
 */
function handleSyncStatus() {
    $user = Auth::validateToken();

    $supabase = SupabaseClient::getInstance();

    // Get last sync time
    $lastSync = $supabase->select('sync_tracking', '*', [
        'user_id' => $user['id']
    ], 'processed_at.desc', 1);

    Response::success([
        'last_sync' => !empty($lastSync) ? $lastSync[0]['processed_at'] : null,
        'server_time' => date('c')
    ], 'Sync status retrieved');
}

/**
 * Get user profile
 */
function handleGetProfile() {
    $user = Auth::validateToken();
    $supabase = SupabaseClient::getInstance();

    $profile = $supabase->select('users', 'id,full_name,email,role,created_at', ['id' => $user['id']]);

    if (empty($profile)) {
        Response::error('Profile not found', 'ERR_USER_001', 404);
        return;
    }

    Response::success($profile[0], 'Profile retrieved');
}

/**
 * Update user profile
 */
function handleUpdateProfile() {
    $user = Auth::validateToken();
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);
    $supabase = SupabaseClient::getInstance();

    $updateData = [];
    if (!empty($input['full_name'])) {
        $updateData['full_name'] = $input['full_name'];
    }

    if (empty($updateData)) {
        Response::error('No fields to update', 'ERR_USER_002', 400);
        return;
    }

    $supabase->update('users', $updateData, ['id' => $user['id']]);

    Audit::log('profile_update', $user['id']);

    Response::success(null, 'Profile updated');
}

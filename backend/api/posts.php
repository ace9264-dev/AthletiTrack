<?php
/**
 * Posts & Training Sessions API
 * POST /api/posts/create - Create announcement or training session
 * GET /api/posts/list - List posts for a team
 * GET /api/posts/{id} - Get post details
 * PUT /api/posts/{id} - Update post
 * DELETE /api/posts/{id} - Delete post
 * GET /api/posts/feed - Get athlete's team feed
 */

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../middleware/Auth.php';
require_once __DIR__ . '/../middleware/Audit.php';
require_once __DIR__ . '/../utils/Response.php';

$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';
$postId = $_GET['post_id'] ?? '';

try {
    switch ($action) {
        case 'create':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleCreatePost();
            break;
        case 'list':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleListPosts();
            break;
        case 'details':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handlePostDetails($postId);
            break;
        case 'update':
            if ($method !== 'PUT') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleUpdatePost($postId);
            break;
        case 'delete':
            if ($method !== 'DELETE') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleDeletePost($postId);
            break;
        case 'feed':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleAthleteFeed();
            break;
        default:
            Response::error('Invalid endpoint', 'ERR_API_001', 404);
    }
} catch (Exception $e) {
    error_log("POSTS_ERROR: " . $e->getMessage());
    Response::error('An error occurred', 'ERR_INTERNAL_001', 500, Config::isDebug() ? $e->getMessage() : null);
}

/**
 * Create post (Coach only)
 */
function handleCreatePost() {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    // Validation
    $errors = [];
    if (empty($input['team_id'])) {
        $errors['team_id'] = 'Team ID is required';
    }
    if (empty($input['type']) || !in_array($input['type'], ['announcement', 'one_time', 'weekly'])) {
        $errors['type'] = 'Type must be announcement, one_time, or weekly';
    }

    // Type-specific validation
    if ($input['type'] === 'one_time') {
        if (empty($input['date'])) {
            $errors['date'] = 'Date is required for one-time sessions';
        }
        if (empty($input['start_time'])) {
            $errors['start_time'] = 'Start time is required';
        }
        if (empty($input['end_time'])) {
            $errors['end_time'] = 'End time is required';
        }
    }

    if ($input['type'] === 'weekly') {
        if (empty($input['days_of_week']) || !is_array($input['days_of_week'])) {
            $errors['days_of_week'] = 'At least one day must be selected';
        }
        if (empty($input['start_time'])) {
            $errors['start_time'] = 'Start time is required';
        }
        if (empty($input['end_time'])) {
            $errors['end_time'] = 'End time is required';
        }
    }

    if (!empty($errors)) {
        Response::validationError($errors);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify team ownership
    $team = $supabase->select('teams', '*', ['id' => $input['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Check for existing weekly schedule
    if ($input['type'] === 'weekly') {
        $existingWeekly = $supabase->select('posts', '*', [
            'team_id' => $input['team_id'],
            'type' => 'weekly'
        ]);

        if (!empty($existingWeekly) && empty($input['confirm_overwrite'])) {
            Response::success([
                'requires_confirmation' => true,
                'message' => 'A weekly schedule already exists. Confirm to overwrite?'
            ], 'Overwrite confirmation required', 200);
            return;
        }

        // Delete existing weekly if confirmed
        if (!empty($existingWeekly) && !empty($input['confirm_overwrite'])) {
            $supabase->delete('posts', ['id' => $existingWeekly[0]['id']]);
        }
    }

    // Prepare schedule data
    $scheduleData = null;
    if ($input['type'] === 'one_time') {
        $scheduleData = json_encode([
            'date' => $input['date'],
            'start_time' => $input['start_time'],
            'end_time' => $input['end_time']
        ]);
    } elseif ($input['type'] === 'weekly') {
        $scheduleData = json_encode([
            'days_of_week' => $input['days_of_week'],
            'start_time' => $input['start_time'],
            'end_time' => $input['end_time']
        ]);
    }

    $postData = [
        'team_id' => $input['team_id'],
        'type' => $input['type'],
        'title' => $input['title'] ?? null,
        'description' => $input['description'] ?? null,
        'schedule_data' => $scheduleData,
        'skill_level_filter' => $input['skill_level_filter'] ?? 'All'
    ];

    $result = $supabase->insert('posts', $postData);

    if (empty($result)) {
        Response::error('Failed to create post', 'ERR_POST_001', 500);
        return;
    }

    $post = $result[0];

    // For one-time sessions, create attendance records for all team members
    if ($input['type'] === 'one_time') {
        createAttendanceRecords($supabase, $post['id'], $input['team_id'], $input['date']);
    }

    Audit::log('post_create', $user['id'], [
        'post_id' => $post['id'],
        'type' => $input['type'],
        'team_id' => $input['team_id']
    ]);

    Response::success([
        'id' => $post['id'],
        'type' => $post['type'],
        'title' => $post['title'],
        'description' => $post['description'],
        'schedule_data' => json_decode($post['schedule_data'] ?? '{}', true),
        'skill_level_filter' => $post['skill_level_filter'],
        'created_at' => $post['created_at']
    ], 'Post created successfully');
}

/**
 * Create attendance records for all team members
 */
function createAttendanceRecords($supabase, $postId, $teamId, $sessionDate) {
    $members = $supabase->select('team_members', '*', ['team_id' => $teamId]);

    foreach ($members as $member) {
        try {
            $supabase->insert('attendance_records', [
                'team_id' => $teamId,
                'user_id' => $member['user_id'],
                'post_id' => $postId,
                'session_date' => $sessionDate,
                'status' => 'absent'
            ]);
        } catch (Exception $e) {
            // Skip duplicates
            error_log("Attendance record creation skipped: " . $e->getMessage());
        }
    }
}

/**
 * List posts for a team
 */
function handleListPosts() {
    $user = Auth::validateToken();
    $teamId = $_GET['team_id'] ?? '';

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_POST_002', 400);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify access
    $team = $supabase->select('teams', '*', ['id' => $teamId]);
    if (empty($team)) {
        Response::error('Team not found', 'ERR_TEAM_003', 404);
        return;
    }

    $hasAccess = false;
    if ($user['role'] === 'coach' && $team[0]['coach_id'] === $user['id']) {
        $hasAccess = true;
    } else {
        $membership = $supabase->select('team_members', '*', [
            'team_id' => $teamId,
            'user_id' => $user['id']
        ]);
        $hasAccess = !empty($membership);
    }

    if (!$hasAccess) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Get posts
    $posts = $supabase->select('posts', '*', ['team_id' => $teamId], 'created_at.desc');

    // Format response
    $result = [];
    foreach ($posts as $post) {
        $formatted = [
            'id' => $post['id'],
            'type' => $post['type'],
            'title' => $post['title'],
            'description' => $post['description'],
            'schedule_data' => json_decode($post['schedule_data'] ?? '{}', true),
            'skill_level_filter' => $post['skill_level_filter'],
            'created_at' => $post['created_at']
        ];

        // Add day indicators for training sessions
        if ($post['type'] === 'one_time' || $post['type'] === 'weekly') {
            $formatted['day_indicators'] = generateDayIndicators($post);
        }

        $result[] = $formatted;
    }

    Response::success($result, 'Posts retrieved');
}

/**
 * Generate day-of-week indicators (green for scheduled, red for unscheduled)
 */
function generateDayIndicators($post) {
    $days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    $scheduleData = json_decode($post['schedule_data'] ?? '{}', true);

    $indicators = [];

    if ($post['type'] === 'one_time') {
        $date = $scheduleData['date'] ?? '';
        $dayOfWeek = date('N', strtotime($date)) - 1; // 0 = Monday

        for ($i = 0; $i < 7; $i++) {
            $indicators[] = [
                'day' => $days[$i],
                'scheduled' => $i === $dayOfWeek
            ];
        }
    } elseif ($post['type'] === 'weekly') {
        $scheduledDays = $scheduleData['days_of_week'] ?? [];

        for ($i = 0; $i < 7; $i++) {
            $indicators[] = [
                'day' => $days[$i],
                'scheduled' => in_array($i + 1, $scheduledDays) // 1 = Monday in DB
            ];
        }
    }

    return $indicators;
}

/**
 * Get post details
 */
function handlePostDetails($postId) {
    $user = Auth::validateToken();

    if (empty($postId)) {
        Response::error('Post ID required', 'ERR_POST_003', 400);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    $posts = $supabase->select('posts', '*', ['id' => $postId]);

    if (empty($posts)) {
        Response::error('Post not found', 'ERR_POST_004', 404);
        return;
    }

    $post = $posts[0];

    // Verify access
    $team = $supabase->select('teams', '*', ['id' => $post['team_id']]);
    if (empty($team)) {
        Response::error('Team not found', 'ERR_TEAM_003', 404);
        return;
    }

    $hasAccess = false;
    if ($user['role'] === 'coach' && $team[0]['coach_id'] === $user['id']) {
        $hasAccess = true;
    } else {
        $membership = $supabase->select('team_members', '*', [
            'team_id' => $post['team_id'],
            'user_id' => $user['id']
        ]);
        $hasAccess = !empty($membership);
    }

    if (!$hasAccess) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    $result = [
        'id' => $post['id'],
        'type' => $post['type'],
        'title' => $post['title'],
        'description' => $post['description'],
        'schedule_data' => json_decode($post['schedule_data'] ?? '{}', true),
        'skill_level_filter' => $post['skill_level_filter'],
        'day_indicators' => generateDayIndicators($post),
        'created_at' => $post['created_at']
    ];

    Response::success($result, 'Post details retrieved');
}

/**
 * Update post (Coach only)
 */
function handleUpdatePost($postId) {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    if (empty($postId)) {
        Response::error('Post ID required', 'ERR_POST_003', 400);
        return;
    }

    $input = json_decode(file_get_contents('php://input'), true);
    $supabase = SupabaseClient::getInstance();

    // Verify ownership
    $posts = $supabase->select('posts', '*', ['id' => $postId]);
    if (empty($posts)) {
        Response::error('Post not found', 'ERR_POST_004', 404);
        return;
    }

    $team = $supabase->select('teams', '*', ['id' => $posts[0]['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    $updateData = [];
    if (isset($input['title'])) $updateData['title'] = $input['title'];
    if (isset($input['description'])) $updateData['description'] = $input['description'];
    if (isset($input['skill_level_filter'])) $updateData['skill_level_filter'] = $input['skill_level_filter'];

    if (empty($updateData)) {
        Response::error('No fields to update', 'ERR_POST_005', 400);
        return;
    }

    $supabase->update('posts', $updateData, ['id' => $postId]);

    Audit::log('post_update', $user['id'], ['post_id' => $postId]);

    Response::success(null, 'Post updated');
}

/**
 * Delete post (Coach only)
 */
function handleDeletePost($postId) {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    if (empty($postId)) {
        Response::error('Post ID required', 'ERR_POST_003', 400);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify ownership
    $posts = $supabase->select('posts', '*', ['id' => $postId]);
    if (empty($posts)) {
        Response::error('Post not found', 'ERR_POST_004', 404);
        return;
    }

    $team = $supabase->select('teams', '*', ['id' => $posts[0]['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    $supabase->delete('posts', ['id' => $postId]);

    Audit::log('post_delete', $user['id'], ['post_id' => $postId]);

    Response::success(null, 'Post deleted');
}

/**
 * Get athlete feed (filtered by skill level)
 */
function handleAthleteFeed() {
    $user = Auth::requireRole('athlete');
    $teamId = $_GET['team_id'] ?? '';

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_POST_002', 400);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify membership
    $membership = $supabase->select('team_members', '*', [
        'team_id' => $teamId,
        'user_id' => $user['id']
    ]);

    if (empty($membership)) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    $skillLevel = $membership[0]['skill_level'];

    // Get posts filtered by skill level
    $posts = $supabase->select('posts', '*', [
        'team_id' => $teamId
    ], 'created_at.desc');

    // Filter by skill level
    $filteredPosts = [];
    foreach ($posts as $post) {
        $filter = $post['skill_level_filter'] ?? 'All';
        if ($filter === 'All' || $filter === $skillLevel) {
            $formatted = [
                'id' => $post['id'],
                'type' => $post['type'],
                'title' => $post['title'],
                'description' => $post['description'],
                'schedule_data' => json_decode($post['schedule_data'] ?? '{}', true),
                'skill_level_filter' => $post['skill_level_filter'],
                'day_indicators' => generateDayIndicators($post),
                'created_at' => $post['created_at']
            ];

            // Add proof status if applicable
            if ($post['type'] === 'one_time') {
                $proof = $supabase->select('training_proof', '*', [
                    'post_id' => $post['id'],
                    'user_id' => $user['id']
                ]);
                $formatted['my_proof'] = !empty($proof) ? $proof[0] : null;
            }

            $filteredPosts[] = $formatted;
        }
    }

    Response::success($filteredPosts, 'Feed retrieved');
}

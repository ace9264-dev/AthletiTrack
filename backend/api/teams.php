<?php
/**
 * Team Management API Endpoints
 * POST /api/teams/create - Create new team
 * GET /api/teams/list - List coach's teams
 * GET /api/teams/{id} - Get team details
 * POST /api/teams/join - Join team via code
 * GET /api/teams/{id}/members - List team members
 * GET /api/teams/{id}/requests - List join requests
 * POST /api/teams/{id}/approve - Approve join request
 * POST /api/teams/{id}/reject - Reject join request
 * PUT /api/teams/{id}/skill - Update athlete skill level
 */

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../middleware/Auth.php';
require_once __DIR__ . '/../middleware/Audit.php';
require_once __DIR__ . '/../utils/Response.php';

$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';
$teamId = $_GET['team_id'] ?? '';

try {
    switch ($action) {
        case 'create':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleCreateTeam();
            break;
        case 'list':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleListTeams();
            break;
        case 'details':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleTeamDetails($teamId);
            break;
        case 'join':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleJoinTeam();
            break;
        case 'members':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleListMembers($teamId);
            break;
        case 'requests':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleListRequests($teamId);
            break;
        case 'approve':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleApproveRequest($teamId);
            break;
        case 'reject':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleRejectRequest($teamId);
            break;
        case 'update-skill':
            if ($method !== 'PUT') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleUpdateSkill($teamId);
            break;
        default:
            Response::error('Invalid endpoint', 'ERR_API_001', 404);
    }
} catch (Exception $e) {
    error_log("TEAM_ERROR: " . $e->getMessage());
    Response::error('An error occurred', 'ERR_INTERNAL_001', 500, Config::isDebug() ? $e->getMessage() : null);
}

/**
 * Create new team (Coach only)
 */
function handleCreateTeam() {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    // Validation
    $errors = [];
    if (empty($input['name']) || strlen($input['name']) < 2) {
        $errors['name'] = 'Team name is required (min 2 characters)';
    }

    if (!empty($errors)) {
        Response::validationError($errors);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Generate unique team code
    $teamCode = generateUniqueTeamCode($supabase);

    $teamData = [
        'coach_id' => $user['id'],
        'name' => $input['name'],
        'description' => $input['description'] ?? null,
        'category' => $input['category'] ?? null,
        'logo_url' => $input['logo_url'] ?? null,
        'team_code' => $teamCode
    ];

    $result = $supabase->insert('teams', $teamData);

    if (empty($result)) {
        Response::error('Failed to create team', 'ERR_TEAM_001', 500);
        return;
    }

    $team = $result[0];

    Audit::log('team_create', $user['id'], ['team_id' => $team['id'], 'team_name' => $team['name']]);

    Response::success([
        'id' => $team['id'],
        'name' => $team['name'],
        'description' => $team['description'],
        'category' => $team['category'],
        'team_code' => $team['team_code'],
        'logo_url' => $team['logo_url'],
        'created_at' => $team['created_at']
    ], 'Team created successfully');
}

/**
 * Generate unique 8-character team code
 */
function generateUniqueTeamCode($supabase) {
    $attempts = 0;
    $maxAttempts = 10;

    while ($attempts < $maxAttempts) {
        $code = strtoupper(substr(md5(uniqid(mt_rand(), true)), 0, 8));

        // Check uniqueness
        $existing = $supabase->select('teams', 'id', ['team_code' => $code]);

        if (empty($existing)) {
            return $code;
        }

        $attempts++;
    }

    throw new Exception('Failed to generate unique team code');
}

/**
 * List teams for current user
 */
function handleListTeams() {
    $user = Auth::validateToken();
    $supabase = SupabaseClient::getInstance();

    if ($user['role'] === 'coach') {
        // Get coach's teams with member counts
        $teams = $supabase->select('teams', '*', ['coach_id' => $user['id']], 'created_at.desc');

        // Add member counts
        foreach ($teams as &$team) {
            $members = $supabase->select('team_members', 'count', ['team_id' => $team['id']]);
            $team['member_count'] = count($members);

            // Get next scheduled training
            $nextTraining = $supabase->select('posts', '*', [
                'team_id' => $team['id'],
                'type' => 'one_time'
            ], 'created_at.desc', 1);

            if (!empty($nextTraining)) {
                $scheduleData = json_decode($nextTraining[0]['schedule_data'] ?? '{}', true);
                $team['next_training'] = $scheduleData['date'] ?? null;
            } else {
                $team['next_training'] = null;
            }
        }
    } else {
        // Get athlete's teams
        $memberships = $supabase->select('team_members', 'team_id,skill_level', ['user_id' => $user['id']]);

        $teams = [];
        foreach ($memberships as $membership) {
            $teamData = $supabase->select('teams', '*', ['id' => $membership['team_id']]);
            if (!empty($teamData)) {
                $team = $teamData[0];
                $team['my_skill_level'] = $membership['skill_level'];

                // Get member count
                $members = $supabase->select('team_members', 'count', ['team_id' => $team['id']]);
                $team['member_count'] = count($members);

                $teams[] = $team;
            }
        }
    }

    Response::success($teams, 'Teams retrieved');
}

/**
 * Get team details
 */
function handleTeamDetails($teamId) {
    $user = Auth::validateToken();
    $supabase = SupabaseClient::getInstance();

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_TEAM_002', 400);
        return;
    }

    // Verify access
    $team = $supabase->select('teams', '*', ['id' => $teamId]);

    if (empty($team)) {
        Response::error('Team not found', 'ERR_TEAM_003', 404);
        return;
    }

    $team = $team[0];

    // Check permissions
    $hasAccess = false;
    if ($user['role'] === 'coach' && $team['coach_id'] === $user['id']) {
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

    // Get pending requests count for coaches
    if ($user['role'] === 'coach') {
        $requests = $supabase->select('join_requests', 'count', [
            'team_id' => $teamId,
            'status' => 'pending'
        ]);
        $team['pending_requests_count'] = count($requests);
    }

    Response::success($team, 'Team details retrieved');
}

/**
 * Join team via code (Athlete only)
 */
function handleJoinTeam() {
    $user = Auth::requireRole('athlete');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['team_code'])) {
        Response::validationError(['team_code' => 'Team code is required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Find team by code
    $teams = $supabase->select('teams', '*', ['team_code' => strtoupper($input['team_code'])]);

    if (empty($teams)) {
        Response::error('Invalid team code. Please check and try again.', 'ERR_TEAM_004', 404);
        return;
    }

    $team = $teams[0];

    // Check if already a member
    $existingMember = $supabase->select('team_members', '*', [
        'team_id' => $team['id'],
        'user_id' => $user['id']
    ]);

    if (!empty($existingMember)) {
        Response::error('You are already a member of this team', 'ERR_TEAM_005', 409);
        return;
    }

    // Check for existing request
    $existingRequest = $supabase->select('join_requests', '*', [
        'team_id' => $team['id'],
        'user_id' => $user['id']
    ]);

    if (!empty($existingRequest) && $existingRequest[0]['status'] === 'pending') {
        Response::error('Join request already pending', 'ERR_TEAM_006', 409);
        return;
    }

    // Create join request
    $request = $supabase->insert('join_requests', [
        'team_id' => $team['id'],
        'user_id' => $user['id'],
        'status' => 'pending'
    ]);

    // Notify coach
    $coach = $supabase->select('users', 'email,full_name', ['id' => $team['coach_id']]);
    if (!empty($coach)) {
        Email::sendJoinRequestNotification($coach[0]['email'], $user['full_name'], $team['name']);
    }

    Audit::log('join_request_sent', $user['id'], ['team_id' => $team['id']]);

    Response::success([
        'team_id' => $team['id'],
        'team_name' => $team['name'],
        'status' => 'pending'
    ], 'Join request sent to coach');
}

/**
 * List team members
 */
function handleListMembers($teamId) {
    $user = Auth::validateToken();
    $supabase = SupabaseClient::getInstance();

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_TEAM_002', 400);
        return;
    }

    // Verify access
    $team = $supabase->select('teams', '*', ['id' => $teamId]);
    if (empty($team)) {
        Response::error('Team not found', 'ERR_TEAM_003', 404);
        return;
    }

    // Permission check
    if ($user['role'] === 'coach' && $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Get members with user details
    $members = $supabase->select('team_members', '*', ['team_id' => $teamId]);

    $result = [];
    foreach ($members as $member) {
        $userData = $supabase->select('users', 'id,full_name,email,created_at', ['id' => $member['user_id']]);
        if (!empty($userData)) {
            $result[] = [
                'id' => $member['id'],
                'user_id' => $member['user_id'],
                'full_name' => $userData[0]['full_name'],
                'email' => $userData[0]['email'],
                'skill_level' => $member['skill_level'],
                'joined_at' => $member['joined_at']
            ];
        }
    }

    Response::success($result, 'Members retrieved');
}

/**
 * List pending join requests
 */
function handleListRequests($teamId) {
    $user = Auth::requireRole('coach');
    $supabase = SupabaseClient::getInstance();

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_TEAM_002', 400);
        return;
    }

    // Verify team ownership
    $team = $supabase->select('teams', '*', ['id' => $teamId]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Get pending requests with athlete details
    $requests = $supabase->select('join_requests', '*', [
        'team_id' => $teamId,
        'status' => 'pending'
    ], 'created_at.desc');

    $result = [];
    foreach ($requests as $request) {
        $athlete = $supabase->select('users', 'id,full_name,email', ['id' => $request['user_id']]);
        if (!empty($athlete)) {
            $result[] = [
                'id' => $request['id'],
                'user_id' => $request['user_id'],
                'full_name' => $athlete[0]['full_name'],
                'email' => $athlete[0]['email'],
                'created_at' => $request['created_at']
            ];
        }
    }

    Response::success($result, 'Join requests retrieved');
}

/**
 * Approve join request
 */
function handleApproveRequest($teamId) {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['request_id'])) {
        Response::validationError(['request_id' => 'Request ID is required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify request belongs to coach's team
    $request = $supabase->select('join_requests', '*', ['id' => $input['request_id']]);

    if (empty($request)) {
        Response::error('Request not found', 'ERR_TEAM_007', 404);
        return;
    }

    $request = $request[0];

    // Verify team ownership
    $team = $supabase->select('teams', '*', ['id' => $request['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Update request status
    $supabase->update('join_requests', ['status' => 'approved'], ['id' => $input['request_id']]);

    // Add to team members
    $supabase->insert('team_members', [
        'team_id' => $request['team_id'],
        'user_id' => $request['user_id'],
        'skill_level' => 'Intermediate'
    ]);

    Audit::log('join_request_approve', $user['id'], [
        'request_id' => $input['request_id'],
        'athlete_id' => $request['user_id'],
        'team_id' => $request['team_id']
    ]);

    Response::success(null, 'Athlete approved and added to team');
}

/**
 * Reject join request
 */
function handleRejectRequest($teamId) {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['request_id'])) {
        Response::validationError(['request_id' => 'Request ID is required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify request belongs to coach's team
    $request = $supabase->select('join_requests', '*', ['id' => $input['request_id']]);

    if (empty($request)) {
        Response::error('Request not found', 'ERR_TEAM_007', 404);
        return;
    }

    $request = $request[0];

    // Verify team ownership
    $team = $supabase->select('teams', '*', ['id' => $request['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Update request status
    $supabase->update('join_requests', ['status' => 'rejected'], ['id' => $input['request_id']]);

    Audit::log('join_request_reject', $user['id'], [
        'request_id' => $input['request_id'],
        'athlete_id' => $request['user_id']
    ]);

    Response::success(null, 'Join request rejected');
}

/**
 * Update athlete skill level
 */
function handleUpdateSkill($teamId) {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['athlete_id']) || empty($input['skill_level'])) {
        Response::validationError([
            'athlete_id' => 'Athlete ID is required',
            'skill_level' => 'Skill level is required'
        ]);
        return;
    }

    if (!in_array($input['skill_level'], ['Beginner', 'Intermediate', 'Expert'])) {
        Response::validationError(['skill_level' => 'Must be Beginner, Intermediate, or Expert']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify team ownership
    $team = $supabase->select('teams', '*', ['id' => $teamId]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Update skill level
    $supabase->update('team_members', 
        ['skill_level' => $input['skill_level']],
        ['team_id' => $teamId, 'user_id' => $input['athlete_id']]
    );

    Audit::log('skill_level_update', $user['id'], [
        'athlete_id' => $input['athlete_id'],
        'team_id' => $teamId,
        'new_level' => $input['skill_level']
    ]);

    Response::success(null, 'Skill level updated');
}

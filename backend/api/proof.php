<?php
/**
 * Training Proof & Attendance API
 * POST /api/proof/upload - Upload training proof
 * GET /api/proof/list - List proofs for a post
 * POST /api/proof/approve - Approve proof (Coach)
 * POST /api/proof/reject - Reject proof (Coach)
 * POST /api/proof/excuse - Submit excuse
 * GET /api/attendance/table - Get attendance table
 * GET /api/attendance/export - Export to Excel
 */

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../middleware/Auth.php';
require_once __DIR__ . '/../middleware/Audit.php';
require_once __DIR__ . '/../utils/FileUpload.php';
require_once __DIR__ . '/../utils/Response.php';

$method = $_SERVER['REQUEST_METHOD'];
$action = $_GET['action'] ?? '';

try {
    switch ($action) {
        case 'upload':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleUploadProof();
            break;
        case 'list':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleListProofs();
            break;
        case 'approve':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleApproveProof();
            break;
        case 'reject':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleRejectProof();
            break;
        case 'excuse':
            if ($method !== 'POST') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleSubmitExcuse();
            break;
        case 'table':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleAttendanceTable();
            break;
        case 'export':
            if ($method !== 'GET') {
                Response::error('Method not allowed', 'ERR_API_002', 405);
                break;
            }
            handleExportExcel();
            break;
        default:
            Response::error('Invalid endpoint', 'ERR_API_001', 404);
    }
} catch (Exception $e) {
    error_log("PROOF_ERROR: " . $e->getMessage());
    Response::error('An error occurred', 'ERR_INTERNAL_001', 500, Config::isDebug() ? $e->getMessage() : null);
}

/**
 * Upload training proof (Athlete)
 */
function handleUploadProof() {
    $user = Auth::requireRole('athlete');
    CSRF::validateToken();

    if (empty($_POST['post_id'])) {
        Response::validationError(['post_id' => 'Post ID is required']);
        return;
    }

    $postId = $_POST['post_id'];
    $message = $_POST['message'] ?? '';

    $supabase = SupabaseClient::getInstance();

    // Verify post exists and athlete has access
    $posts = $supabase->select('posts', '*', ['id' => $postId]);
    if (empty($posts)) {
        Response::error('Training session not found', 'ERR_POST_004', 404);
        return;
    }

    $post = $posts[0];

    // Verify membership
    $membership = $supabase->select('team_members', '*', [
        'team_id' => $post['team_id'],
        'user_id' => $user['id']
    ]);

    if (empty($membership)) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Check skill level filter
    $filter = $post['skill_level_filter'] ?? 'All';
    if ($filter !== 'All' && $filter !== $membership[0]['skill_level']) {
        Response::error('This session is not available for your skill level', 'ERR_POST_006', 403);
        return;
    }

    // Check for existing proof
    $existingProof = $supabase->select('training_proof', '*', [
        'post_id' => $postId,
        'user_id' => $user['id']
    ]);

    if (!empty($existingProof)) {
        Response::error('You have already submitted proof for this session', 'ERR_PROOF_001', 409);
        return;
    }

    // Process file upload
    if (empty($_FILES['proof_file'])) {
        Response::validationError(['proof_file' => 'Proof file is required']);
        return;
    }

    try {
        $fileData = FileUpload::process($_FILES['proof_file'], $user['id'], 'proof');

        // Compress images
        if (strpos($fileData['mime_type'], 'image/') === 0) {
            $fileData['content'] = FileUpload::compressImage($fileData['content']);
        }

        // Upload to Supabase Storage
        $storage = SupabaseStorage::getInstance();
        $bucket = 'proof-files';
        $path = $fileData['filename'];

        $uploadResult = $storage->upload($bucket, $path, $fileData['content'], $fileData['mime_type']);
        $fileUrl = $storage->getPublicUrl($bucket, $path);

        // Create proof record
        $proof = $supabase->insert('training_proof', [
            'post_id' => $postId,
            'user_id' => $user['id'],
            'file_url' => $fileUrl,
            'file_type' => $fileData['mime_type'],
            'message' => $message,
            'status' => 'pending',
            'submitted_at' => date('c')
        ]);

        if (empty($proof)) {
            Response::error('Failed to save proof record', 'ERR_PROOF_002', 500);
            return;
        }

        $proof = $proof[0];

        // Update attendance record if exists
        $attendance = $supabase->select('attendance_records', '*', [
            'post_id' => $postId,
            'user_id' => $user['id']
        ]);

        if (!empty($attendance)) {
            $supabase->update('attendance_records', [
                'status' => 'present',
                'proof_id' => $proof['id']
            ], ['id' => $attendance[0]['id']]);
        }

        Audit::log('proof_upload', $user['id'], [
            'post_id' => $postId,
            'proof_id' => $proof['id']
        ]);

        Response::success([
            'id' => $proof['id'],
            'file_url' => $fileUrl,
            'file_type' => $fileData['mime_type'],
            'status' => 'pending',
            'submitted_at' => $proof['submitted_at']
        ], 'Proof uploaded successfully');

    } catch (Exception $e) {
        Response::error($e->getMessage(), 'ERR_UPLOAD_001', 400);
    }
}

/**
 * List proofs for a post (Coach)
 */
function handleListProofs() {
    $user = Auth::requireRole('coach');
    $postId = $_GET['post_id'] ?? '';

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

    // Get proofs with athlete details
    $proofs = $supabase->select('training_proof', '*', ['post_id' => $postId], 'submitted_at.desc');

    $result = [];
    foreach ($proofs as $proof) {
        $athlete = $supabase->select('users', 'id,full_name,email', ['id' => $proof['user_id']]);

        $result[] = [
            'id' => $proof['id'],
            'athlete_id' => $proof['user_id'],
            'athlete_name' => $athlete[0]['full_name'] ?? 'Unknown',
            'file_url' => $proof['file_url'],
            'file_type' => $proof['file_type'],
            'message' => $proof['message'],
            'status' => $proof['status'],
            'coach_note' => $proof['coach_note'],
            'submitted_at' => $proof['submitted_at']
        ];
    }

    Response::success($result, 'Proofs retrieved');
}

/**
 * Approve proof (Coach)
 */
function handleApproveProof() {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['proof_id'])) {
        Response::validationError(['proof_id' => 'Proof ID is required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Get proof
    $proofs = $supabase->select('training_proof', '*', ['id' => $input['proof_id']]);
    if (empty($proofs)) {
        Response::error('Proof not found', 'ERR_PROOF_003', 404);
        return;
    }

    $proof = $proofs[0];

    // Verify ownership through post -> team
    $posts = $supabase->select('posts', '*', ['id' => $proof['post_id']]);
    if (empty($posts)) {
        Response::error('Post not found', 'ERR_POST_004', 404);
        return;
    }

    $team = $supabase->select('teams', '*', ['id' => $posts[0]['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Update proof status
    $supabase->update('training_proof', [
        'status' => 'approved',
        'coach_note' => $input['note'] ?? null
    ], ['id' => $input['proof_id']]);

    // Update attendance record
    $attendance = $supabase->select('attendance_records', '*', [
        'post_id' => $proof['post_id'],
        'user_id' => $proof['user_id']
    ]);

    if (!empty($attendance)) {
        $supabase->update('attendance_records', [
            'status' => 'present',
            'proof_id' => $proof['id']
        ], ['id' => $attendance[0]['id']]);
    }

    // Notify athlete
    $athlete = $supabase->select('users', 'email', ['id' => $proof['user_id']]);
    if (!empty($athlete)) {
        Email::sendProofNotification($athlete[0]['email'], 'approved', $posts[0]['title'] ?? 'Training Session');
    }

    Audit::log('proof_approve', $user['id'], [
        'proof_id' => $input['proof_id'],
        'athlete_id' => $proof['user_id']
    ]);

    Response::success(null, 'Proof approved');
}

/**
 * Reject proof (Coach)
 */
function handleRejectProof() {
    $user = Auth::requireRole('coach');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['proof_id'])) {
        Response::validationError(['proof_id' => 'Proof ID is required']);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Get proof
    $proofs = $supabase->select('training_proof', '*', ['id' => $input['proof_id']]);
    if (empty($proofs)) {
        Response::error('Proof not found', 'ERR_PROOF_003', 404);
        return;
    }

    $proof = $proofs[0];

    // Verify ownership
    $posts = $supabase->select('posts', '*', ['id' => $proof['post_id']]);
    if (empty($posts)) {
        Response::error('Post not found', 'ERR_POST_004', 404);
        return;
    }

    $team = $supabase->select('teams', '*', ['id' => $posts[0]['team_id']]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Update proof status
    $supabase->update('training_proof', [
        'status' => 'rejected',
        'coach_note' => $input['note'] ?? null
    ], ['id' => $input['proof_id']]);

    // Update attendance record to absent
    $attendance = $supabase->select('attendance_records', '*', [
        'post_id' => $proof['post_id'],
        'user_id' => $proof['user_id']
    ]);

    if (!empty($attendance)) {
        $supabase->update('attendance_records', [
            'status' => 'absent',
            'proof_id' => null
        ], ['id' => $attendance[0]['id']]);
    }

    // Notify athlete
    $athlete = $supabase->select('users', 'email', ['id' => $proof['user_id']]);
    if (!empty($athlete)) {
        Email::sendProofNotification($athlete[0]['email'], 'rejected', $posts[0]['title'] ?? 'Training Session');
    }

    Audit::log('proof_reject', $user['id'], [
        'proof_id' => $input['proof_id'],
        'athlete_id' => $proof['user_id'],
        'note' => $input['note'] ?? null
    ]);

    Response::success(null, 'Proof rejected');
}

/**
 * Submit excuse (Athlete)
 */
function handleSubmitExcuse() {
    $user = Auth::requireRole('athlete');
    CSRF::validateToken();

    $input = json_decode(file_get_contents('php://input'), true);

    if (empty($input['post_id'])) {
        Response::validationError(['post_id' => 'Post ID is required']);
        return;
    }
    if (empty($input['explanation'])) {
        Response::validationError(['explanation' => 'Explanation is required']);
        return;
    }

    $postId = $input['post_id'];
    $supabase = SupabaseClient::getInstance();

    // Verify post exists and athlete has access
    $posts = $supabase->select('posts', '*', ['id' => $postId]);
    if (empty($posts)) {
        Response::error('Training session not found', 'ERR_POST_004', 404);
        return;
    }

    $post = $posts[0];

    // Verify membership
    $membership = $supabase->select('team_members', '*', [
        'team_id' => $post['team_id'],
        'user_id' => $user['id']
    ]);

    if (empty($membership)) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Handle file upload if present
    $fileUrl = null;
    if (!empty($_FILES['excuse_file'])) {
        try {
            $fileData = FileUpload::process($_FILES['excuse_file'], $user['id'], 'excuse');

            $storage = SupabaseStorage::getInstance();
            $bucket = 'excuse-files';
            $path = $fileData['filename'];

            $storage->upload($bucket, $path, $fileData['content'], $fileData['mime_type']);
            $fileUrl = $storage->getPublicUrl($bucket, $path);
        } catch (Exception $e) {
            Response::error($e->getMessage(), 'ERR_UPLOAD_002', 400);
            return;
        }
    }

    // Create excuse record
    $excuse = $supabase->insert('excuses', [
        'user_id' => $user['id'],
        'post_id' => $postId,
        'file_url' => $fileUrl,
        'explanation' => $input['explanation']
    ]);

    // Update attendance record
    $attendance = $supabase->select('attendance_records', '*', [
        'post_id' => $postId,
        'user_id' => $user['id']
    ]);

    if (!empty($attendance)) {
        $supabase->update('attendance_records', [
            'status' => 'excused'
        ], ['id' => $attendance[0]['id']]);
    }

    Audit::log('excuse_submit', $user['id'], ['post_id' => $postId]);

    Response::success([
        'id' => $excuse[0]['id'] ?? null,
        'file_url' => $fileUrl,
        'explanation' => $input['explanation']
    ], 'Excuse submitted');
}

/**
 * Get attendance table (Coach)
 */
function handleAttendanceTable() {
    $user = Auth::requireRole('coach');
    $teamId = $_GET['team_id'] ?? '';

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_TEAM_002', 400);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify ownership
    $team = $supabase->select('teams', '*', ['id' => $teamId]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Get all team members
    $members = $supabase->select('team_members', '*', ['team_id' => $teamId]);

    // Get all one-time posts and past weekly occurrences
    $posts = $supabase->select('posts', '*', ['team_id' => $teamId]);

    $sessionColumns = [];
    $athleteRows = [];

    // Build session columns
    foreach ($posts as $post) {
        if ($post['type'] === 'one_time') {
            $scheduleData = json_decode($post['schedule_data'] ?? '{}', true);
            $sessionColumns[] = [
                'id' => $post['id'],
                'type' => 'one_time',
                'date' => $scheduleData['date'] ?? '',
                'time' => ($scheduleData['start_time'] ?? '') . ' - ' . ($scheduleData['end_time'] ?? ''),
                'title' => $post['title'] ?? 'Training'
            ];
        } elseif ($post['type'] === 'weekly') {
            // Generate occurrences for past 90 days
            $scheduleData = json_decode($post['schedule_data'] ?? '{}', true);
            $daysOfWeek = $scheduleData['days_of_week'] ?? [];

            $startDate = new DateTime($post['created_at']);
            $endDate = new DateTime();
            $endDate->modify('-1 day'); // Only show past dates

            $interval = new DateInterval('P1D');
            $period = new DatePeriod($startDate, $interval, $endDate);

            foreach ($period as $date) {
                $dayOfWeek = (int)$date->format('N'); // 1 = Monday
                if (in_array($dayOfWeek, $daysOfWeek)) {
                    $sessionColumns[] = [
                        'id' => $post['id'] . '_' . $date->format('Y-m-d'),
                        'post_id' => $post['id'],
                        'type' => 'weekly_occurrence',
                        'date' => $date->format('Y-m-d'),
                        'time' => ($scheduleData['start_time'] ?? '') . ' - ' . ($scheduleData['end_time'] ?? ''),
                        'title' => $post['title'] ?? 'Weekly Training'
                    ];
                }
            }
        }
    }

    // Sort columns by date
    usort($sessionColumns, function($a, $b) {
        return strcmp($a['date'], $b['date']);
    });

    // Build athlete rows with attendance data
    foreach ($members as $member) {
        $athlete = $supabase->select('users', 'id,full_name', ['id' => $member['user_id']]);
        if (empty($athlete)) continue;

        $row = [
            'athlete_id' => $member['user_id'],
            'athlete_name' => $athlete[0]['full_name'],
            'skill_level' => $member['skill_level'],
            'sessions' => []
        ];

        foreach ($sessionColumns as $session) {
            $status = 'absent';
            $proofId = null;

            // Check attendance record
            if ($session['type'] === 'one_time') {
                $attendance = $supabase->select('attendance_records', '*', [
                    'post_id' => $session['id'],
                    'user_id' => $member['user_id']
                ]);
            } else {
                $attendance = $supabase->select('attendance_records', '*', [
                    'post_id' => $session['post_id'],
                    'user_id' => $member['user_id'],
                    'session_date' => $session['date']
                ]);
            }

            if (!empty($attendance)) {
                $status = $attendance[0]['status'];
                $proofId = $attendance[0]['proof_id'];
            }

            $row['sessions'][] = [
                'session_id' => $session['id'],
                'date' => $session['date'],
                'time' => $session['time'],
                'status' => $status,
                'proof_id' => $proofId,
                'type' => $session['type']
            ];
        }

        $athleteRows[] = $row;
    }

    Response::success([
        'athletes' => $athleteRows,
        'sessions' => array_map(function($s) {
            return [
                'id' => $s['id'],
                'date' => $s['date'],
                'time' => $s['time'],
                'title' => $s['title']
            ];
        }, $sessionColumns)
    ], 'Attendance table retrieved');
}

/**
 * Export attendance to Excel
 */
function handleExportExcel() {
    $user = Auth::requireRole('coach');
    $teamId = $_GET['team_id'] ?? '';

    if (empty($teamId)) {
        Response::error('Team ID required', 'ERR_TEAM_002', 400);
        return;
    }

    $supabase = SupabaseClient::getInstance();

    // Verify ownership
    $team = $supabase->select('teams', '*', ['id' => $teamId]);
    if (empty($team) || $team[0]['coach_id'] !== $user['id']) {
        Response::error('Access denied', 'ERR_AUTH_003', 403);
        return;
    }

    // Get attendance data (reuse logic from handleAttendanceTable)
    // For simplicity, we'll generate a CSV that Excel can open

    $members = $supabase->select('team_members', '*', ['team_id' => $teamId]);
    $posts = $supabase->select('posts', '*', ['team_id' => $teamId]);

    // Build CSV
    $csv = [];

    // Header row with session dates
    $header = ['Athlete Name', 'Skill Level'];
    $sessions = [];

    foreach ($posts as $post) {
        if ($post['type'] === 'one_time') {
            $scheduleData = json_decode($post['schedule_data'] ?? '{}', true);
            $sessions[] = [
                'id' => $post['id'],
                'date' => $scheduleData['date'] ?? '',
                'label' => ($scheduleData['date'] ?? '') . ' ' . ($scheduleData['start_time'] ?? '')
            ];
        }
    }

    foreach ($sessions as $session) {
        $header[] = $session['label'];
    }
    $csv[] = $header;

    // Data rows
    foreach ($members as $member) {
        $athlete = $supabase->select('users', 'full_name', ['id' => $member['user_id']]);
        if (empty($athlete)) continue;

        $row = [
            $athlete[0]['full_name'],
            $member['skill_level']
        ];

        foreach ($sessions as $session) {
            $attendance = $supabase->select('attendance_records', 'status', [
                'post_id' => $session['id'],
                'user_id' => $member['user_id']
            ]);

            $status = !empty($attendance) ? $attendance[0]['status'] : 'absent';
            $row[] = $status;
        }

        $csv[] = $row;
    }

    // Generate filename
    $filename = 'attendance_' . $team[0]['name'] . '_' . date('Y-m-d') . '.csv';

    // Output CSV
    header('Content-Type: text/csv; charset=utf-8');
    header('Content-Disposition: attachment; filename="' . $filename . '"');

    $output = fopen('php://output', 'w');
    foreach ($csv as $row) {
        fputcsv($output, $row);
    }
    fclose($output);

    Audit::log('data_export', $user['id'], [
        'team_id' => $teamId,
        'type' => 'attendance_csv'
    ]);

    exit;
}

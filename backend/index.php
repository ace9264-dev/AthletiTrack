<?php
/**
 * AthletiTrack API Router
 * Main entry point for all API requests
 */

require_once __DIR__ . '/config/config.php';

// Parse request
$requestUri = $_SERVER['REQUEST_URI'] ?? '';
$path = parse_url($requestUri, PHP_URL_PATH);
$path = str_replace('/api/', '', $path);
$path = str_replace('/index.php', '', $path);
$parts = explode('/', trim($path, '/'));

$endpoint = $parts[0] ?? '';

// Route to appropriate handler
switch ($endpoint) {
    case 'auth':
        require_once __DIR__ . '/api/auth.php';
        break;
    case 'teams':
        require_once __DIR__ . '/api/teams.php';
        break;
    case 'posts':
        require_once __DIR__ . '/api/posts.php';
        break;
    case 'proof':
        require_once __DIR__ . '/api/proof.php';
        break;
    case 'calendar':
        require_once __DIR__ . '/api/calendar.php';
        break;
    default:
        header('Content-Type: application/json');
        http_response_code(404);
        echo json_encode([
            'success' => false,
            'error' => 'ERR_API_001',
            'message' => 'Invalid API endpoint',
            'timestamp' => date('c')
        ]);
}

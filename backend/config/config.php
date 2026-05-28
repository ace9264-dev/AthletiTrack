<?php
/**
 * AthletiTrack - Backend Configuration
 * Central configuration for all API endpoints
 */

require_once __DIR__ . '/../vendor/autoload.php';

// Load environment variables
$dotenv = Dotenv\Dotenv::createImmutable(dirname(__DIR__));
$dotenv->safeLoad();

// Error handling
if ($_ENV['APP_ENV'] === 'production') {
    error_reporting(E_ALL);
    ini_set('display_errors', '0');
    ini_set('log_errors', '1');
} else {
    error_reporting(E_ALL);
    ini_set('display_errors', '1');
}

// CORS Headers
$allowedOrigins = explode(',', $_ENV['CORS_ALLOWED_ORIGINS'] ?? '*');
$origin = $_SERVER['HTTP_ORIGIN'] ?? '*';

if (in_array($origin, $allowedOrigins) || in_array('*', $allowedOrigins)) {
    header("Access-Control-Allow-Origin: $origin");
}
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, X-CSRF-Token, X-Client-ID');
header('Access-Control-Allow-Credentials: true');
header('Content-Type: application/json; charset=utf-8');

// Handle preflight
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// Database Configuration
class Config {
    public static function get($key, $default = null) {
        return $_ENV[$key] ?? $default;
    }

    public static function supabaseUrl() {
        return self::get('SUPABASE_URL');
    }

    public static function supabaseKey() {
        return self::get('SUPABASE_KEY');
    }

    public static function jwtSecret() {
        return self::get('JWT_SECRET');
    }

    public static function jwtExpiry() {
        return (int) self::get('JWT_EXPIRY_HOURS', 24);
    }

    public static function bcryptCost() {
        return (int) self::get('BCRYPT_COST', 12);
    }

    public static function smtpConfig() {
        return [
            'host' => self::get('SMTP_HOST', 'smtp.gmail.com'),
            'port' => (int) self::get('SMTP_PORT', 587),
            'username' => self::get('SMTP_USERNAME'),
            'password' => self::get('SMTP_PASSWORD'),
            'from_name' => self::get('SMTP_FROM_NAME', 'AthletiTrack'),
            'from_email' => self::get('SMTP_FROM_EMAIL', 'noreply@athletitrack.com')
        ];
    }

    public static function maxFileSize() {
        return (int) self::get('MAX_FILE_SIZE', 10485760);
    }

    public static function allowedMimeTypes() {
        return explode(',', self::get('ALLOWED_MIME_TYPES', 'image/jpeg,image/png,video/mp4,application/pdf'));
    }

    public static function csrfSecret() {
        return self::get('CSRF_TOKEN_SECRET', self::get('JWT_SECRET'));
    }

    public static function appUrl() {
        return self::get('APP_URL', '');
    }

    public static function isDebug() {
        return self::get('APP_DEBUG', 'false') === 'true';
    }
}

// Supabase Client
class SupabaseClient {
    private static $instance = null;
    private $url;
    private $key;
    private $headers;

    private function __construct() {
        $this->url = Config::supabaseUrl();
        $this->key = Config::supabaseKey();
        $this->headers = [
            'apikey: ' . $this->key,
            'Authorization: Bearer ' . $this->key,
            'Content-Type: application/json'
        ];
    }

    public static function getInstance() {
        if (self::$instance === null) {
            self::$instance = new self();
        }
        return self::$instance;
    }

    public function request($method, $endpoint, $data = null, $queryParams = []) {
        $url = $this->url . '/rest/v1/' . $endpoint;

        if (!empty($queryParams)) {
            $url .= '?' . http_build_query($queryParams);
        }

        $ch = curl_init($url);
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_CUSTOMREQUEST, $method);
        curl_setopt($ch, CURLOPT_HTTPHEADER, $this->headers);

        if ($data !== null) {
            curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($data));
        }

        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, true);
        curl_setopt($ch, CURLOPT_SSL_VERIFYHOST, 2);

        $response = curl_exec($ch);
        $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $error = curl_error($ch);
        curl_close($ch);

        if ($error) {
            throw new Exception("cURL Error: $error");
        }

        $decoded = json_decode($response, true);

        if ($httpCode >= 400) {
            $errorMsg = $decoded['message'] ?? $decoded['error'] ?? 'Unknown error';
            throw new Exception("Supabase Error ($httpCode): $errorMsg", $httpCode);
        }

        return $decoded ?? [];
    }

    public function select($table, $columns = '*', $filters = [], $order = null, $limit = null) {
        $params = ['select' => $columns];

        foreach ($filters as $key => $value) {
            if (is_array($value)) {
                $params[$key] = $value['operator'] . '.' . $value['value'];
            } else {
                $params[$key] = 'eq.' . $value;
            }
        }

        if ($order) {
            $params['order'] = $order;
        }
        if ($limit) {
            $params['limit'] = $limit;
        }

        return $this->request('GET', $table, null, $params);
    }

    public function insert($table, $data) {
        return $this->request('POST', $table, $data, ['select' => '*']);
    }

    public function update($table, $data, $filters) {
        $params = [];
        foreach ($filters as $key => $value) {
            $params[$key] = 'eq.' . $value;
        }
        return $this->request('PATCH', $table, $data, $params);
    }

    public function delete($table, $filters) {
        $params = [];
        foreach ($filters as $key => $value) {
            $params[$key] = 'eq.' . $value;
        }
        return $this->request('DELETE', $table, null, $params);
    }

    public function rpc($function, $params = []) {
        return $this->request('POST', 'rpc/' . $function, $params);
    }
}

// Storage Client
class SupabaseStorage {
    private static $instance = null;
    private $url;
    private $key;

    private function __construct() {
        $this->url = Config::supabaseUrl();
        $this->key = Config::supabaseKey();
    }

    public static function getInstance() {
        if (self::$instance === null) {
            self::$instance = new self();
        }
        return self::$instance;
    }

    public function upload($bucket, $path, $fileData, $contentType) {
        $url = $this->url . '/storage/v1/object/' . $bucket . '/' . $path;

        $headers = [
            'Authorization: Bearer ' . $this->key,
            'Content-Type: ' . $contentType,
            'x-upsert: true'
        ];

        $ch = curl_init($url);
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_CUSTOMREQUEST, 'POST');
        curl_setopt($ch, CURLOPT_POSTFIELDS, $fileData);
        curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, true);

        $response = curl_exec($ch);
        $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);

        if ($httpCode >= 400) {
            throw new Exception("Storage upload failed: $response");
        }

        return json_decode($response, true);
    }

    public function getPublicUrl($bucket, $path) {
        return $this->url . '/storage/v1/object/public/' . $bucket . '/' . $path;
    }
}

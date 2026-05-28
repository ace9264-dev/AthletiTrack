<?php
/**
 * Standardized API Response Handler
 */

class Response {

    public static function success($data, $message = 'Success', $code = 200) {
        http_response_code($code);
        echo json_encode([
            'success' => true,
            'message' => $message,
            'data' => $data,
            'timestamp' => date('c')
        ]);
    }

    public static function error($message, $errorCode = 'ERR_UNKNOWN', $code = 400, $details = null) {
        http_response_code($code);
        $response = [
            'success' => false,
            'error' => $errorCode,
            'message' => $message,
            'timestamp' => date('c')
        ];
        if ($details && Config::isDebug()) {
            $response['details'] = $details;
        }
        echo json_encode($response);
    }

    public static function validationError($errors, $code = 'ERR_VALIDATION_001') {
        http_response_code(422);
        echo json_encode([
            'success' => false,
            'error' => $code,
            'message' => 'Validation failed',
            'errors' => $errors,
            'timestamp' => date('c')
        ]);
    }

    public static function paginated($data, $page, $perPage, $total) {
        http_response_code(200);
        echo json_encode([
            'success' => true,
            'data' => $data,
            'pagination' => [
                'page' => $page,
                'per_page' => $perPage,
                'total' => $total,
                'total_pages' => ceil($total / $perPage)
            ],
            'timestamp' => date('c')
        ]);
    }
}

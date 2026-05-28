<?php
/**
 * File Upload Utility with Security Validation
 * MIME type checking, malware scanning, size limits
 */

require_once __DIR__ . '/../config/config.php';

class FileUpload {

    private static $allowedMimeTypes = [
        'image/jpeg' => ['jpg', 'jpeg'],
        'image/png' => ['png'],
        'video/mp4' => ['mp4'],
        'application/pdf' => ['pdf'],
        'application/msword' => ['doc'],
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document' => ['docx']
    ];

    private static $magicBytes = [
        'image/jpeg' => [[0xFF, 0xD8, 0xFF]],
        'image/png' => [[0x89, 0x50, 0x4E, 0x47]],
        'video/mp4' => [[0x00, 0x00, 0x00], [0x66, 0x74, 0x79, 0x70]],
        'application/pdf' => [[0x25, 0x50, 0x44, 0x46]]
    ];

    /**
     * Validate and process file upload
     */
    public static function process($file, $userId, $type = 'proof') {
        // Check upload errors
        if ($file['error'] !== UPLOAD_ERR_OK) {
            throw new Exception("Upload failed with error code: " . $file['error']);
        }

        // Check file size
        if ($file['size'] > Config::maxFileSize()) {
            throw new Exception("File too large. Maximum size: " . (Config::maxFileSize() / 1048576) . "MB");
        }

        // Validate MIME type
        $finfo = new finfo(FILEINFO_MIME_TYPE);
        $realMimeType = $finfo->file($file['tmp_name']);

        if (!isset(self::$allowedMimeTypes[$realMimeType])) {
            throw new Exception("Invalid file type. Allowed: JPEG, PNG, MP4, PDF, DOC, DOCX");
        }

        // Verify magic bytes
        if (!self::verifyMagicBytes($file['tmp_name'], $realMimeType)) {
            throw new Exception("File content does not match declared type. Possible spoofing attempt.");
        }

        // Scan for malware if ClamAV is available
        if (Config::get('CLAMAV_SOCKET')) {
            self::scanForMalware($file['tmp_name']);
        }

        // Generate safe filename
        $extension = self::$allowedMimeTypes[$realMimeType][0];
        $filename = $type . '_' . $userId . '_' . uniqid() . '_' . time() . '.' . $extension;

        // Read file content
        $fileContent = file_get_contents($file['tmp_name']);

        return [
            'content' => $fileContent,
            'filename' => $filename,
            'mime_type' => $realMimeType,
            'size' => $file['size'],
            'extension' => $extension
        ];
    }

    /**
     * Verify file magic bytes
     */
    private static function verifyMagicBytes($filepath, $expectedMime) {
        if (!isset(self::$magicBytes[$expectedMime])) {
            return true; // Skip if we don't have magic bytes for this type
        }

        $handle = fopen($filepath, 'rb');
        if (!$handle) return false;

        $bytes = fread($handle, 8);
        fclose($handle);

        $fileBytes = array_values(unpack('C*', $bytes));

        foreach (self::$magicBytes[$expectedMime] as $signature) {
            $match = true;
            foreach ($signature as $i => $byte) {
                if (!isset($fileBytes[$i]) || $fileBytes[$i] !== $byte) {
                    $match = false;
                    break;
                }
            }
            if ($match) return true;
        }

        return false;
    }

    /**
     * Scan file with ClamAV
     */
    private static function scanForMalware($filepath) {
        $socketPath = Config::get('CLAMAV_SOCKET');

        if (empty($socketPath) || !file_exists($socketPath)) {
            return true; // Skip if ClamAV not available
        }

        try {
            $socket = socket_create(AF_UNIX, SOCK_STREAM, 0);
            if (!socket_connect($socket, $socketPath)) {
                error_log("ClamAV connection failed");
                return true;
            }

            // Send SCAN command
            $command = "SCAN $filepath
";
            socket_write($socket, $command, strlen($command));

            $response = socket_read($socket, 4096);
            socket_close($socket);

            if (strpos($response, 'FOUND') !== false) {
                throw new Exception("Malware detected in uploaded file. Upload rejected.");
            }

        } catch (Exception $e) {
            if (strpos($e->getMessage(), 'Malware detected') !== false) {
                throw $e;
            }
            error_log("ClamAV scan error: " . $e->getMessage());
        }

        return true;
    }

    /**
     * Compress image to reduce size
     */
    public static function compressImage($fileData, $maxWidth = 1920, $quality = 85) {
        if (!extension_loaded('gd')) {
            return $fileData; // Return original if GD not available
        }

        $image = imagecreatefromstring($fileData);
        if (!$image) return $fileData;

        $width = imagesx($image);
        $height = imagesy($image);

        if ($width <= $maxWidth) {
            imagedestroy($image);
            return $fileData;
        }

        $ratio = $maxWidth / $width;
        $newWidth = $maxWidth;
        $newHeight = floor($height * $ratio);

        $newImage = imagecreatetruecolor($newWidth, $newHeight);
        imagecopyresampled($newImage, $image, 0, 0, 0, 0, $newWidth, $newHeight, $width, $height);

        ob_start();
        imagejpeg($newImage, null, $quality);
        $compressed = ob_get_clean();

        imagedestroy($image);
        imagedestroy($newImage);

        return $compressed;
    }
}

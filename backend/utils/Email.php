<?php
/**
 * Email Utility - PHP Mailer with Gmail SMTP
 * Handles OTP delivery and notifications
 */

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../vendor/phpmailer/phpmailer/src/PHPMailer.php';
require_once __DIR__ . '/../vendor/phpmailer/phpmailer/src/SMTP.php';
require_once __DIR__ . '/../vendor/phpmailer/phpmailer/src/Exception.php';

use PHPMailer\PHPMailer\PHPMailer;
use PHPMailer\PHPMailer\SMTP;
use PHPMailer\PHPMailer\Exception;

class Email {
    private static $mailer = null;

    private static function getMailer() {
        if (self::$mailer === null) {
            $config = Config::smtpConfig();

            $mail = new PHPMailer(true);
            $mail->isSMTP();
            $mail->Host = $config['host'];
            $mail->SMTPAuth = true;
            $mail->Username = $config['username'];
            $mail->Password = $config['password'];
            $mail->SMTPSecure = PHPMailer::ENCRYPTION_STARTTLS;
            $mail->Port = $config['port'];
            $mail->setFrom($config['from_email'], $config['from_name']);
            $mail->isHTML(true);

            self::$mailer = $mail;
        }
        return self::$mailer;
    }

    /**
     * Send OTP email
     */
    public static function sendOTP($email, $otp, $name = '') {
        try {
            $mail = self::getMailer();
            $mail->clearAddresses();
            $mail->addAddress($email, $name);

            $mail->Subject = 'AthletiTrack - Your Verification Code';
            $mail->Body = self::getOTPTemplate($otp, $name);
            $mail->AltBody = "Your AthletiTrack verification code is: $otp. This code expires in 5 minutes.";

            $mail->send();
            return true;

        } catch (Exception $e) {
            error_log("EMAIL_SEND_FAILED: " . $e->getMessage());
            return false;
        }
    }

    /**
     * Send join request notification to coach
     */
    public static function sendJoinRequestNotification($coachEmail, $athleteName, $teamName) {
        try {
            $mail = self::getMailer();
            $mail->clearAddresses();
            $mail->addAddress($coachEmail);

            $mail->Subject = "AthletiTrack - New Join Request for $teamName";
            $mail->Body = "
                <h2>New Join Request</h2>
                <p><strong>$athleteName</strong> has requested to join <strong>$teamName</strong>.</p>
                <p>Please open the AthletiTrack app to approve or reject this request.</p>
                <br>
                <p style='color: #666;'>AthletiTrack - Athlete Training Monitoring System</p>
            ";

            $mail->send();
            return true;

        } catch (Exception $e) {
            error_log("EMAIL_SEND_FAILED: " . $e->getMessage());
            return false;
        }
    }

    /**
     * Send proof approval notification
     */
    public static function sendProofNotification($athleteEmail, $status, $sessionTitle) {
        try {
            $mail = self::getMailer();
            $mail->clearAddresses();
            $mail->addAddress($athleteEmail);

            $statusText = $status === 'approved' ? 'approved' : 'rejected';
            $color = $status === 'approved' ? '#4CAF50' : '#F44336';

            $mail->Subject = "AthletiTrack - Training Proof $statusText";
            $mail->Body = "
                <h2>Training Proof Update</h2>
                <p>Your proof for <strong>$sessionTitle</strong> has been <span style='color: $color; font-weight: bold;'>$statusText</span>.</p>
                <p>Check the AthletiTrack app for more details.</p>
            ";

            $mail->send();
            return true;

        } catch (Exception $e) {
            error_log("EMAIL_SEND_FAILED: " . $e->getMessage());
            return false;
        }
    }

    private static function getOTPTemplate($otp, $name) {
        $greeting = $name ? "Hello $name," : "Hello,";
        return "
            <div style='font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;'>
                <div style='background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); padding: 30px; text-align: center; color: white;'>
                    <h1 style='margin: 0; font-size: 28px;'>AthletiTrack</h1>
                    <p style='margin: 10px 0 0 0; opacity: 0.9;'>Athlete Training Monitoring System</p>
                </div>
                <div style='padding: 40px 30px; background: #fff;'>
                    <p style='font-size: 16px; color: #333;'>$greeting</p>
                    <p style='font-size: 16px; color: #333;'>Your verification code is:</p>
                    <div style='background: #f5f5f5; border-radius: 8px; padding: 20px; text-align: center; margin: 20px 0;'>
                        <span style='font-size: 36px; font-weight: bold; letter-spacing: 8px; color: #667eea;'>$otp</span>
                    </div>
                    <p style='font-size: 14px; color: #666;'>This code expires in <strong>5 minutes</strong>.</p>
                    <p style='font-size: 14px; color: #666;'>If you didn't request this code, please ignore this email.</p>
                </div>
                <div style='padding: 20px 30px; background: #f9f9f9; text-align: center; border-top: 1px solid #eee;'>
                    <p style='font-size: 12px; color: #999; margin: 0;'>AthletiTrack - Eastern Visayas State University</p>
                </div>
            </div>
        ";
    }
}

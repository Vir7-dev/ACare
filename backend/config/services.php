<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'brevo' => [
        'key' => env('BREVO_API_KEY'),
    ],

    // Pembayaran pelanggan (Payment Request API v3). Kunci mode Test
    // diawali xnd_development_; jangan pernah di-commit.
    'xendit' => [
        'secret_key' => env('XENDIT_SECRET_KEY'),
        'webhook_token' => env('XENDIT_WEBHOOK_TOKEN'),
        'url' => env('XENDIT_URL', 'https://api.xendit.co'),
    ],

    // Rute jalan teknisi -> pelanggan (OSRM). Bawaan server demo publik,
    // tanpa kunci API; RUTE_AKTIF=false untuk mematikan (garis lurus).
    'rute' => [
        'aktif' => env('RUTE_AKTIF', true),
        'osrm_url' => env('RUTE_OSRM_URL', 'https://router.project-osrm.org'),
    ],

    // Notifikasi push (FCM HTTP v1): path file service account di luar git
    // (relatif terhadap folder backend), atau langsung isi JSON-nya.
    'firebase' => [
        'credentials' => env('FIREBASE_CREDENTIALS'),
        'project_id' => env('FIREBASE_PROJECT_ID'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

];

<?php

namespace App\Support;

/** Fitur yang hanya boleh hidup saat ACare dipakai sebagai demo. */
class ModeDemo
{
    /** Tombol simulasi pembayaran boleh dipakai. Tidak pernah dengan kunci Xendit Live. */
    public static function bisaSimulasiBayar(): bool
    {
        return (bool) config('demo.aktif')
            && ! str_starts_with((string) config('services.xendit.secret_key'), 'xnd_production_');
    }
}

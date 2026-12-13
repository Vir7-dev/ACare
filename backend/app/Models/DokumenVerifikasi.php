<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DokumenVerifikasi extends Model
{
    /** Dokumen yang wajib diunggah saat registrasi teknisi. */
    public const JENIS_WAJIB = ['cv', 'lamaran_kerja', 'ktp', 'ijazah', 'pas_foto'];

    /** Disk privat: dokumen tidak bisa dibuka lewat URL publik. */
    public const DISK = 'local';

    // Hasil pemeriksaan Admin (kolom status).
    public const MENUNGGU = 'menunggu';

    public const VALID = 'valid';

    public const TIDAK_VALID = 'tidak_valid';

    protected $table = 'dokumen_verifikasi';

    protected $primaryKey = 'id_dokumen';

    public $timestamps = false;

    protected $fillable = ['id_teknisi', 'jenis_dokumen', 'path_file', 'status', 'diperiksa_pada'];

    /** Nilai awal di model, sama dengan default kolom. */
    protected $attributes = ['status' => self::MENUNGGU];

    protected function casts(): array
    {
        return ['diperiksa_pada' => 'datetime'];
    }

    public function teknisi(): BelongsTo
    {
        return $this->belongsTo(Teknisi::class, 'id_teknisi', 'id_pengguna');
    }
}

<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Pembayaran;
use App\Models\PengajuanDana;
use App\Models\Pengguna;
use App\Models\Pesanan;
use App\Models\Teknisi;
use App\Services\Pemberitahu;
use Carbon\CarbonInterface;
use Illuminate\Contracts\View\View;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class PencairanController extends Controller
{
    private const BULAN = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

    public const STATUS = ['Menunggu', 'Disetujui', 'Selesai Ditransfer', 'Ditolak'];

    private const ALUR = [
        'Menunggu' => ['Disetujui', 'Ditolak'],
        'Disetujui' => ['Selesai Ditransfer', 'Ditolak'],
        'Selesai Ditransfer' => [],
        'Ditolak' => [],
    ];

    /** Tombol Batalkan setelah salah klik. Uang yang sudah ditransfer tidak bisa ditarik lagi. */
    private const ALUR_PULIH = [
        'Menunggu' => [],
        'Disetujui' => ['Menunggu'],
        'Selesai Ditransfer' => [],
        'Ditolak' => ['Menunggu', 'Disetujui'],
    ];

    private static function keStatusDb(string $labelStatus): string
    {
        return match ($labelStatus) {
            'Menunggu' => 'menunggu',
            'Disetujui' => 'disetujui',
            'Selesai Ditransfer' => 'selesai_ditransfer',
            'Ditolak' => 'ditolak',
            default => 'menunggu',
        };
    }

    private static function keLabelStatus(?string $statusDb): string
    {
        return match (strtolower((string) $statusDb)) {
            'menunggu' => 'Menunggu',
            'disetujui' => 'Disetujui',
            'selesai_ditransfer' => 'Selesai Ditransfer',
            'ditolak' => 'Ditolak',
            default => 'Menunggu',
        };
    }

    private static function formatWaktuTransfer(?CarbonInterface $waktu): ?string
    {
        if (! $waktu) {
            return null;
        }
        // Database menyimpan UTC; tampilkan dalam WIB.
        $waktu = $waktu->copy()->timezone('Asia/Jakarta');

        return $waktu->day.' '.self::BULAN[$waktu->month - 1].' '.$waktu->year.', '.$waktu->format('H:i').' WIB';
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public static function daftarPengajuan(): array
    {
        $list = PengajuanDana::query()
            ->with(['pemohon', 'pesanan'])
            ->orderByDesc('dibuat_pada')
            ->get();

        return $list->map(function (PengajuanDana $item): array {
            $waktu = $item->dibuat_pada?->copy()->timezone('Asia/Jakarta');
            $tanggal = $waktu
                ? $waktu->day.' '.self::BULAN[$waktu->month - 1].' '.$waktu->year
                : '-';
            $jam = $waktu ? $waktu->format('H:i').' WIB' : '-';

            $isPencairan = strtolower((string) $item->jenis) === PengajuanDana::PENCAIRAN;
            $jenisLabel = $isPencairan ? 'Pencairan' : 'Refund';
            $peranLabel = strtolower((string) ($item->pemohon?->role ?? '')) === Pengguna::ROLE_TEKNISI
                ? 'Teknisi'
                : 'Pelanggan';

            $nominal = (float) $item->nominal;
            $pesananTerkait = [];
            if ($item->pesanan) {
                $keteranganPesanan = $item->pesanan->jenis_ac
                    ? 'AC '.$item->pesanan->jenis_ac.($item->pesanan->pk ? ' '.$item->pesanan->pk.' PK' : '')
                    : 'Pesanan AC';
                $pesananTerkait[] = [
                    'id' => (string) $item->pesanan->id_pesanan,
                    'keterangan' => $keteranganPesanan,
                    'nominal' => $nominal,
                ];
            } elseif ($item->id_pesanan) {
                $pesananTerkait[] = [
                    'id' => (string) $item->id_pesanan,
                    'keterangan' => 'Pesanan',
                    'nominal' => $nominal,
                ];
            }

            $statusLabel = self::keLabelStatus($item->status);
            $waktuTransfer = $statusLabel === 'Selesai Ditransfer'
                ? (self::formatWaktuTransfer($item->diproses_pada) ?? '-')
                : null;

            return [
                'id' => (string) $item->id_pengajuan,
                'jenis' => $jenisLabel,
                'tanggal' => $tanggal,
                'jam' => $jam,
                'pemohon' => $item->pemohon?->nama ?? 'Pengguna',
                'peran' => $peranLabel,
                'tujuan' => [
                    'jenis' => 'Bank',
                    'nama' => $item->nama_bank ?: '-',
                    'nomor' => $item->no_rekening ?: '-',
                    'atas_nama' => $item->atas_nama ?: ($item->pemohon?->nama ?? '-'),
                ],
                'pesanan' => $pesananTerkait,
                'alasan_pengajuan' => ! $isPencairan ? ($item->alasan ?: null) : null,
                'nominal' => $nominal,
                'status' => $statusLabel,
                'alasan' => $statusLabel === 'Ditolak' ? ($item->alasan_penolakan ?: '-') : null,
                'referensi' => $statusLabel === 'Selesai Ditransfer' ? ($item->referensi_transfer ?: '-') : null,
                'waktu_transfer' => $waktuTransfer,
            ];
        })->values()->all();
    }

    /**
     * Jumlah pengajuan yang masih menunggu keputusan Admin.
     */
    public static function jumlahMenunggu(): int
    {
        return PengajuanDana::query()
            ->where('status', 'menunggu')
            ->count();
    }

    /**
     * Ubah status satu atau beberapa pengajuan.
     */
    public function ubahStatus(Request $request): JsonResponse
    {
        $data = $request->validate([
            'pulihkan' => ['sometimes', 'boolean'],
            'perubahan' => ['required', 'array', 'min:1', 'max:50'],
            'perubahan.*.id' => ['required'],
            'perubahan.*.status' => ['required', 'in:'.implode(',', self::STATUS)],
            'perubahan.*.alasan' => ['nullable', 'string', 'max:200'],
            'perubahan.*.referensi' => ['nullable', 'string', 'max:60'],
        ]);

        $pulihkan = (bool) ($data['pulihkan'] ?? false);
        $adminId = session('admin_id')
            ?? Pengguna::query()->where('role', Pengguna::ROLE_ADMIN)->value('id_pengguna');

        // Semua atau tidak sama sekali. Tiap baris dikunci supaya dua Admin
        // tidak memproses pengajuan yang sama bersamaan.
        $hasil = DB::transaction(function () use ($data, $pulihkan, $adminId): array {
            $hasil = [];
            foreach ($data['perubahan'] as $ubah) {
                $item = PengajuanDana::query()->lockForUpdate()->find((int) $ubah['id']);
                if (! $item) {
                    $this->tolak('Pengajuan tidak ditemukan.', 404);
                }
                $this->periksaPerubahan($item, $ubah, $pulihkan);
                $hasil[(string) $item->id_pengajuan] = $this->terapkan($item, $ubah, (int) $adminId);
            }

            return $hasil;
        });

        return response()->json(['ok' => true, 'menunggu' => self::jumlahMenunggu(), 'catatan' => $hasil]);
    }

    /** @param  array<string, mixed>  $ubah */
    private function periksaPerubahan(PengajuanDana $item, array $ubah, bool $pulihkan): void
    {
        $dari = self::keLabelStatus($item->status);
        $alur = $pulihkan ? self::ALUR_PULIH : self::ALUR;
        if (! in_array($ubah['status'], $alur[$dari], true)) {
            $this->tolak($dari === 'Selesai Ditransfer'
                ? 'Pengajuan '.$item->id_pengajuan.' sudah selesai ditransfer dan tidak bisa diubah lagi.'
                : 'Pengajuan '.$item->id_pengajuan.' tidak bisa diubah dari '.$dari.' ke '.$ubah['status'].'.');
        }
        if ($ubah['status'] === 'Ditolak' && trim((string) ($ubah['alasan'] ?? '')) === '') {
            $this->tolak('Alasan penolakan wajib diisi.');
        }
        if ($ubah['status'] === 'Selesai Ditransfer' && trim((string) ($ubah['referensi'] ?? '')) === '') {
            $this->tolak('Referensi transfer wajib diisi.');
        }
        if ($dari === 'Ditolak' && ! $this->danaMasihAda($item)) {
            $this->tolak('Pengajuan '.$item->id_pengajuan.' tidak bisa dipulihkan karena dananya sudah diajukan lagi.');
        }
    }

    /**
     * Setelah ditolak, pemohon bisa mengajukan ulang dana yang sama.
     * Penolakannya tidak boleh dipulihkan lagi supaya dana tidak keluar dua kali.
     */
    private function danaMasihAda(PengajuanDana $item): bool
    {
        if ($item->jenis === PengajuanDana::REFUND) {
            return ! PengajuanDana::query()
                ->where('jenis', PengajuanDana::REFUND)
                ->where('id_pesanan', $item->id_pesanan)
                ->whereKeyNot($item->id_pengajuan)
                ->where('status', '!=', 'ditolak')
                ->exists();
        }
        // Kunci yang sama dengan pengajuan pencairan dari aplikasi.
        $teknisi = Teknisi::query()->whereKey($item->id_pemohon)->lockForUpdate()->first();

        return $teknisi !== null && $teknisi->saldo() >= (float) $item->nominal;
    }

    /**
     * @param  array<string, mixed>  $ubah
     * @return array<string, mixed>
     */
    private function terapkan(PengajuanDana $item, array $ubah, int $adminId): array
    {
        $statusDb = self::keStatusDb($ubah['status']);
        $item->status = $statusDb;
        $item->id_admin = $adminId;
        $item->diproses_pada = $statusDb === 'menunggu' ? null : now();
        $item->alasan_penolakan = $statusDb === 'ditolak' ? trim((string) $ubah['alasan']) : null;
        $item->referensi_transfer = $statusDb === 'selesai_ditransfer' ? trim((string) $ubah['referensi']) : null;
        $item->save();

        if ($statusDb === 'selesai_ditransfer') {
            $this->tandaiDikembalikan($item);
        }
        $this->beritahuPemohon($item);

        return [
            'status' => $ubah['status'],
            'alasan' => $item->alasan_penolakan,
            'referensi' => $item->referensi_transfer,
            'waktu_transfer' => $statusDb === 'selesai_ditransfer' ? self::formatWaktuTransfer($item->diproses_pada) : null,
        ];
    }

    /**
     * Refund selesai ditransfer: dana tertahan yang termasuk pengajuan ini
     * menjadi `dikembalikan`. Pembayaran yang masuk setelah pengajuan dibuat
     * tidak ikut, karena nominalnya belum dihitung.
     */
    private function tandaiDikembalikan(PengajuanDana $item): void
    {
        if ($item->jenis !== PengajuanDana::REFUND || ! $item->id_pesanan) {
            return;
        }
        Pembayaran::query()->where('id_pesanan', $item->id_pesanan)
            ->where('status_pembayaran', Pembayaran::TERTAHAN)
            ->where(fn ($q) => $q->whereNull('waktu_pembayaran')
                ->orWhere('waktu_pembayaran', '<=', $item->dibuat_pada))
            ->update(['status_pembayaran' => Pembayaran::DIKEMBALIKAN]);
    }

    /** Hentikan dan batalkan seluruh perubahan dalam permintaan ini. */
    private function tolak(string $pesan, int $status = 422): never
    {
        throw new HttpResponseException(response()->json(['pesan' => $pesan], $status));
    }

    /** Beri tahu teknisi/pelanggan bahwa pengajuannya diproses Admin. */
    private function beritahuPemohon(PengajuanDana $item): void
    {
        $jenis = $item->jenis === PengajuanDana::REFUND ? 'Refund' : 'Pencairan';
        $nominal = 'Rp'.number_format((float) $item->nominal, 0, ',', '.');
        [$judul, $isi] = match ($item->status) {
            'disetujui' => ["{$jenis} disetujui", "{$jenis} {$nominal} disetujui dan segera ditransfer."],
            'selesai_ditransfer' => ["{$jenis} sudah ditransfer", "{$nominal} sudah ditransfer ke {$item->nama_bank} {$item->no_rekening}."
                .($item->referensi_transfer ? " Referensi: {$item->referensi_transfer}." : '')],
            'ditolak' => ["{$jenis} ditolak", 'Alasan: '.($item->alasan_penolakan ?: '-')],
            default => [null, null],
        };
        if ($judul === null) {
            return;
        }
        app(Pemberitahu::class)->kirim(
            (int) $item->id_pemohon,
            $item->jenis === PengajuanDana::REFUND ? 'refund' : 'pencairan',
            $judul, $isi, $item->id_pesanan ? Pesanan::find($item->id_pesanan) : null,
        );
    }

    public function index(Request $request): View
    {
        $statusAwal = in_array($request->query('status'), self::STATUS, true)
            ? $request->query('status')
            : 'Semua';

        $idTransaksi = Pesanan::query()
            ->orderByDesc('id_pesanan')
            ->limit(100)
            ->pluck('id_pesanan')
            ->map(fn ($id): string => (string) $id)
            ->values()
            ->all();

        return view('admin.pencairan-refund', [
            'pengajuanList' => self::daftarPengajuan(),
            'statusAwal' => $statusAwal,
            'idTransaksi' => $idTransaksi,
        ]);
    }
}

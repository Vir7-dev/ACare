<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\RatingUlasan;
use Illuminate\Contracts\View\View;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UlasanController extends Controller
{
    /**
     * Alasan yang bisa dipilih Admin saat menyembunyikan ulasan.
     *
     * @var array<int, string>
     */
    public const ALASAN = [
        'Kata kasar atau menghina',
        'Memuat data pribadi',
        'Spam atau promosi',
        'Tidak relevan dengan layanan',
        'Lainnya',
    ];

    private const BULAN = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

    /** Kode tampilan ulasan, misal ULS-000012 (id_rating 12). */
    public static function kode(int $idRating): string
    {
        return 'ULS-'.str_pad((string) $idRating, 6, '0', STR_PAD_LEFT);
    }

    private static function idDariKode(string $kode): ?int
    {
        return preg_match('/^ULS-(\d+)$/', $kode, $m) ? (int) $m[1] : null;
    }

    /**
     * Rating dan ulasan pelanggan dari tabel rating_ulasan, terbaru dulu.
     *
     * @return array<int, array<string, mixed>>
     */
    public static function daftarUlasan(): array
    {
        return RatingUlasan::query()
            ->with(['pesanan.pelanggan', 'pesanan.teknisi.pengguna', 'pesanan.detail'])
            ->latest('id_rating')
            ->limit(500)
            ->get()
            ->map(function (RatingUlasan $r): array {
                $p = $r->pesanan;
                $waktu = $r->dibuat_pada?->copy()->timezone('Asia/Jakarta');

                return [
                    'id' => self::kode($r->id_rating),
                    'tanggal' => $waktu ? $waktu->day.' '.self::BULAN[$waktu->month - 1].' '.$waktu->year : '-',
                    'jam' => $waktu ? $waktu->format('H:i').' WIB' : '-',
                    'pelanggan' => $p?->pelanggan?->nama ?? '-',
                    'teknisi' => $p?->teknisi?->pengguna?->nama ?? '-',
                    'order_id' => $p ? (string) $p->id_pesanan : '-',
                    'layanan' => $p?->detail->firstWhere('jenis_item', 'layanan')?->nama_item ?? '-',
                    'rating' => (int) $r->rating,
                    'ulasan' => $r->ulasan ?? '',
                    'pilihan' => $r->tag ?? [],
                    'status' => $r->ditampilkan ? 'Tayang' : 'Disembunyikan',
                    'alasan' => $r->ditampilkan ? null : $r->alasan_disembunyikan,
                ];
            })->values()->all();
    }

    /**
     * Jumlah ulasan yang disembunyikan.
     */
    public static function jumlahDisembunyikan(): int
    {
        return RatingUlasan::query()->where('ditampilkan', false)->count();
    }

    /**
     * Sembunyikan atau tayangkan kembali satu atau beberapa ulasan
     * (juga dipakai untuk membatalkan perubahan).
     */
    public function ubahStatus(Request $request): JsonResponse
    {
        $data = $request->validate([
            'perubahan' => ['required', 'array', 'min:1', 'max:50'],
            'perubahan.*.id' => ['required', 'string'],
            'perubahan.*.status' => ['required', 'in:Tayang,Disembunyikan'],
            'perubahan.*.alasan' => ['nullable', 'string', 'max:120'],
        ]);

        $ulasan = [];
        foreach ($data['perubahan'] as $ubah) {
            $idRating = self::idDariKode($ubah['id']);
            $r = $idRating ? RatingUlasan::query()->find($idRating) : null;
            if (! $r) {
                return response()->json(['pesan' => 'Ulasan tidak ditemukan.'], 404);
            }
            $ulasan[$ubah['id']] = $r;
            if ($ubah['status'] === 'Disembunyikan' && trim((string) ($ubah['alasan'] ?? '')) === '') {
                return response()->json(['pesan' => 'Alasan menyembunyikan ulasan wajib diisi.'], 422);
            }
        }

        foreach ($data['perubahan'] as $ubah) {
            $sembunyi = $ubah['status'] === 'Disembunyikan';
            $ulasan[$ubah['id']]->update([
                'ditampilkan' => ! $sembunyi,
                'alasan_disembunyikan' => $sembunyi ? trim((string) $ubah['alasan']) : null,
            ]);
        }

        return response()->json(['ok' => true, 'disembunyikan' => self::jumlahDisembunyikan()]);
    }

    public function index(Request $request): View
    {
        $statusAwal = in_array($request->query('status'), ['Tayang', 'Disembunyikan'], true)
            ? $request->query('status')
            : 'Semua';

        return view('admin.moderasi-ulasan', [
            'ulasanList' => self::daftarUlasan(),
            'statusAwal' => $statusAwal,
            'alasanList' => self::ALASAN,
            'idTransaksi' => array_column(TransaksiController::daftarTransaksi(), 'id'),
        ]);
    }
}

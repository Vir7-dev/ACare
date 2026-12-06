<?php

namespace App\Http\Requests\Api;

use App\Models\Layanan;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class BuatPesananRequest extends ApiRequest
{
    /** Jumlah unit AC maksimal dalam satu pesanan (sama dengan aplikasi). */
    public const MAKS_UNIT = 5;

    /** Jenis AC yang bisa dipilih. */
    public const JENIS_AC = ['split', 'cassette', 'standing', 'window'];

    /** Pilihan kapasitas di aplikasi. */
    public const PILIHAN_PK = [0.5, 1, 1.5, 2];

    /** Jadwal paling jauh dari hari ini. */
    public const MAKS_HARI_JADWAL = 30;

    private ?Layanan $layanan = null;

    public function rules(): array
    {
        $idPengguna = $this->user()->id_pengguna;

        return [
            'id_layanan' => ['required', 'integer',
                Rule::exists('layanan', 'id_layanan')->where('status_layanan', 'aktif')],
            // Daftar unit AC (tiap unit boleh berbeda). Format lama tetap
            // diterima: jumlah_unit + jenis_ac/pk/merek yang sama untuk semua unit.
            'unit' => ['nullable', 'array', 'min:1', 'max:'.self::MAKS_UNIT],
            'unit.*' => ['array'],
            'unit.*.jenis_ac' => ['required', Rule::in(self::JENIS_AC)],
            'unit.*.pk' => ['required', 'numeric', Rule::in(self::PILIHAN_PK)],
            'unit.*.merek' => ['nullable', 'string', 'max:50'],
            'jumlah_unit' => ['required_without:unit', 'integer', 'min:1', 'max:'.self::MAKS_UNIT],
            'jenis_ac' => ['required_without:unit', Rule::in(self::JENIS_AC)],
            'pk' => ['required_without:unit', 'numeric', Rule::in(self::PILIHAN_PK)],
            'merek' => ['nullable', 'string', 'max:50'],
            'id_lokasi' => ['required', 'integer',
                Rule::exists('lokasi', 'id_lokasi')
                    ->where('id_pengguna', $idPengguna)
                    ->whereNull('dihapus_pada')],
            'detail_lokasi' => ['nullable', 'string', 'max:150'],
            // Toleransi 10 menit untuk pesanan "sekarang" yang dikirim agak lambat.
            'jadwal_service' => ['required', 'date',
                'after_or_equal:'.now()->subMinutes(10)->toDateTimeString(),
                'before:'.now()->addDays(self::MAKS_HARI_JADWAL)->toDateTimeString()],
            'catatan' => ['nullable', 'string', 'max:500'],
            // Jadwal ulang ke teknisi dari pesanan yang sudah selesai.
            'id_pesanan_asal' => ['nullable', 'integer'],
            'detail_layanan' => ['nullable', 'array'],
            'detail_layanan.keluhan' => ['nullable', 'array', 'max:10'],
            'detail_layanan.keluhan.*' => ['string', 'max:100'],
            'detail_layanan.jenis_freon' => ['nullable', Rule::in(Layanan::JENIS_FREON)],
            'detail_layanan.jenis_pekerjaan' => ['nullable', Rule::in(Layanan::JENIS_PEKERJAAN)],
        ];
    }

    /** Isian wajib bergantung pada layanan yang dipilih. */
    public function after(): array
    {
        return [function (Validator $v) {
            $layanan = $this->layanan();
            if ($layanan === null) {
                return;
            }
            if ($layanan->nama_layanan === Layanan::ISI_FREON && ! $this->input('detail_layanan.jenis_freon')) {
                $v->errors()->add('detail_layanan.jenis_freon', 'Jenis freon wajib dipilih.');
            }
            if ($layanan->nama_layanan === Layanan::BONGKAR_PASANG && ! $this->input('detail_layanan.jenis_pekerjaan')) {
                $v->errors()->add('detail_layanan.jenis_pekerjaan', 'Jenis pekerjaan wajib dipilih.');
            }
        }];
    }

    public function layanan(): ?Layanan
    {
        return $this->layanan ??= Layanan::find($this->input('id_layanan'));
    }

    /**
     * Daftar unit AC yang sudah divalidasi, bentuk seragam untuk disimpan.
     *
     * @return list<array{jenis_ac: string, pk: float, merek: ?string}>
     */
    public function unitAc(): array
    {
        $rapikan = fn (?string $m) => ($m = trim((string) $m)) === '' ? null : $m;
        $unit = $this->validated('unit');
        if (is_array($unit) && $unit !== []) {
            return array_values(array_map(fn (array $u) => [
                'jenis_ac' => $u['jenis_ac'],
                'pk' => (float) $u['pk'],
                'merek' => $rapikan($u['merek'] ?? null),
            ], $unit));
        }

        return array_fill(0, (int) $this->validated('jumlah_unit'), [
            'jenis_ac' => $this->validated('jenis_ac'),
            'pk' => (float) $this->validated('pk'),
            'merek' => $rapikan($this->validated('merek')),
        ]);
    }

    /** Hanya isian yang berlaku untuk layanan yang dipilih yang disimpan. */
    public function detailLayanan(): array
    {
        $isi = (array) $this->validated('detail_layanan', []);

        return array_filter(match ($this->layanan()?->nama_layanan) {
            Layanan::SERVICE_AC => ['keluhan' => array_values($isi['keluhan'] ?? [])],
            Layanan::ISI_FREON => ['jenis_freon' => $isi['jenis_freon'] ?? null],
            Layanan::BONGKAR_PASANG => ['jenis_pekerjaan' => $isi['jenis_pekerjaan'] ?? null],
            default => [],
        });
    }

    public function attributes(): array
    {
        return [
            ...parent::attributes(),
            'id_layanan' => 'layanan',
            'unit' => 'daftar unit AC',
            'unit.*.jenis_ac' => 'jenis AC unit',
            'unit.*.pk' => 'kapasitas PK unit',
            'unit.*.merek' => 'merek AC unit',
            'jumlah_unit' => 'jumlah unit',
            'jenis_ac' => 'jenis AC',
            'pk' => 'kapasitas PK',
            'merek' => 'merek AC',
            'id_lokasi' => 'alamat',
            'detail_lokasi' => 'detail lokasi',
            'jadwal_service' => 'jadwal servis',
            'catatan' => 'catatan',
        ];
    }

    public function messages(): array
    {
        return [
            ...parent::messages(),
            'jadwal_service.after_or_equal' => 'Jadwal servis tidak boleh di masa lalu.',
            'unit.max' => 'Maksimal '.self::MAKS_UNIT.' unit AC dalam satu pesanan.',
            'jadwal_service.before' => 'Jadwal servis paling lambat '.self::MAKS_HARI_JADWAL.' hari dari sekarang.',
        ];
    }
}

<?php

namespace App\Http\Requests\Api;

use App\Models\Pengguna;
use App\Support\NomorTelepon;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

/**
 * Ubah profil sebagian: kolom yang tidak dikirim tidak diubah. Kolom
 * kendaraan dan "tentang saya" hanya berlaku untuk teknisi.
 *
 * Data terkunci (lihat Pengguna::kolomTerkunci): email semua akun dan nama
 * teknisi (sesuai dokumen verifikasi). Nilai yang sama tetap diterima.
 * Mengganti rekening pencairan teknisi wajib menyertakan kata_sandi.
 */
class UbahProfilRequest extends ApiRequest
{
    protected function prepareForValidation(): void
    {
        $ubah = [];
        if ($this->has('nama')) {
            $ubah['nama'] = trim((string) $this->input('nama'));
        }
        if ($this->has('email')) {
            $ubah['email'] = strtolower(trim((string) $this->input('email')));
        }
        if ($this->has('no_telepon')) {
            $ubah['no_telepon'] = NomorTelepon::normalkan($this->input('no_telepon'));
        }
        if ($this->has('no_rekening')) {
            $ubah['no_rekening'] = preg_replace('/\D+/', '', (string) $this->input('no_rekening'));
        }
        if ($this->has('plat_nomor')) {
            $ubah['plat_nomor'] = strtoupper(trim((string) $this->input('plat_nomor')));
        }
        $this->merge($ubah);
    }

    public function rules(): array
    {
        $id = $this->user()->id_pengguna;

        return [
            'nama' => ['sometimes', 'required', 'string', 'max:100'],
            'email' => ['sometimes', 'required', 'email', 'max:150',
                Rule::unique('pengguna', 'email')->ignore($id, 'id_pengguna')],
            'no_telepon' => ['sometimes', 'required', 'regex:'.NomorTelepon::POLA,
                Rule::unique('pengguna', 'no_telepon')->ignore($id, 'id_pengguna')],
            'jenis_kendaraan' => ['sometimes', 'required', 'string', 'max:50'],
            'plat_nomor' => ['sometimes', 'required', 'string', 'max:15', 'regex:'.DaftarTeknisiRequest::POLA_PLAT],
            'deskripsi' => ['sometimes', 'nullable', 'string', 'max:300'],
            // Rekening pencairan teknisi; pengajuan lama tetap ke rekening lama.
            'nama_bank' => ['sometimes', 'required', 'string', 'max:50'],
            'no_rekening' => ['sometimes', 'required', 'regex:/^[0-9]{5,30}$/'],
            'atas_nama' => ['sometimes', 'required', 'string', 'max:100'],
            'kata_sandi' => ['nullable', 'string'],
        ];
    }

    public function after(): array
    {
        return [function (Validator $v) {
            /** @var Pengguna $pengguna */
            $pengguna = $this->user();

            foreach ($pengguna->kolomTerkunci() as $kolom) {
                if ($this->has($kolom) && (string) $this->input($kolom) !== (string) $pengguna->{$kolom}) {
                    $v->errors()->add($kolom, match ($kolom) {
                        'email' => 'Email tidak bisa diubah. Hubungi Admin bila perlu.',
                        default => 'Nama teknisi sesuai data verifikasi dan tidak bisa diubah.',
                    });
                }
            }

            $teknisi = $pengguna->teknisi;
            if ($pengguna->role !== Pengguna::ROLE_TEKNISI || ! $teknisi) {
                return;
            }
            $gantiRekening = collect(['nama_bank', 'no_rekening', 'atas_nama'])
                ->contains(fn ($k) => $this->has($k) && (string) $this->input($k) !== (string) $teknisi->{$k});
            if ($gantiRekening && ! Hash::check((string) $this->input('kata_sandi'), $pengguna->kata_sandi)) {
                $v->errors()->add('kata_sandi', $this->filled('kata_sandi')
                    ? 'Kata sandi tidak sesuai.'
                    : 'Masukkan kata sandi untuk mengganti rekening.');
            }
        }];
    }
}

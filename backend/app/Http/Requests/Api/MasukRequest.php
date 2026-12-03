<?php

namespace App\Http\Requests\Api;

use App\Models\Pengguna;

/** Masuk aplikasi dengan email dan kata sandi (nomor telepon tidak dipakai untuk login). */
class MasukRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'email' => ['required', 'string', 'email', 'max:150'],
            'kata_sandi' => ['required', 'string'],
            'peran' => ['required', 'in:'.Pengguna::ROLE_PELANGGAN.','.Pengguna::ROLE_TEKNISI],
            'nama_perangkat' => ['nullable', 'string', 'max:100'],
        ];
    }

    /** Email yang sudah diseragamkan (huruf kecil, tanpa spasi). */
    public function email(): string
    {
        return strtolower(trim((string) $this->input('email')));
    }
}

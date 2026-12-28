<?php

namespace App\Console\Commands;

use App\Models\Pengguna;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

/** Ganti kata sandi satu akun dari terminal (misal akun contoh atau Admin). */
class GantiKataSandi extends Command
{
    protected $signature = 'akun:kata-sandi {email : Email akun yang diganti kata sandinya}';

    protected $description = 'Ganti kata sandi akun dan keluarkan dari semua perangkat';

    public function handle(): int
    {
        $pengguna = Pengguna::query()->where('email', trim((string) $this->argument('email')))->first();
        if (! $pengguna) {
            $this->error('Akun tidak ditemukan.');

            return self::FAILURE;
        }

        // Diketik tersembunyi, tidak lewat argumen, supaya tidak tersimpan di riwayat terminal.
        $sandi = (string) $this->secret("Kata sandi baru untuk {$pengguna->nama} ({$pengguna->role}), minimal 8 karakter");
        if (mb_strlen($sandi) < 8) {
            $this->error('Kata sandi minimal 8 karakter.');

            return self::FAILURE;
        }
        if ($sandi !== (string) $this->secret('Ulangi kata sandi baru')) {
            $this->error('Kata sandi tidak sama.');

            return self::FAILURE;
        }

        DB::transaction(function () use ($pengguna, $sandi) {
            $pengguna->update(['kata_sandi' => $sandi]);
            $pengguna->tokens()->delete();
        });
        $this->info('Kata sandi diganti.');

        return self::SUCCESS;
    }
}

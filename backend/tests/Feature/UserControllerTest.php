<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class UserControllerTest extends TestCase
{
    use RefreshDatabase;

    public function test_dapat_menampilkan_semua_pengguna(): void
    {
        User::factory()->count(3)->create();

        $this->getJson('/api/users')
            ->assertOk()
            ->assertJsonCount(3);
    }

    public function test_dapat_menampilkan_pengguna_dengan_id(): void
    {
        $user = User::factory()->create();

        $this->getJson("/api/users/{$user->id}")
            ->assertOk()
            ->assertJson([
                'id' => $user->id,
                'email' => $user->email,
            ]);
    }

    public function test_menampilkan_404_jika_pengguna_tidak_ditemukan(): void
    {
        $this->getJson('/api/users/999999')
            ->assertNotFound();
    }

    public function test_dapat_membuat_pengguna_baru(): void
    {
        $this->postJson('/api/users', [
            'name' => 'Dina Safitri',
            'email' => 'dina@example.com',
            'password' => 'password123',
        ])
            ->assertCreated()
            ->assertJson([
                'email' => 'dina@example.com',
            ]);

        $this->assertDatabaseHas('users', [
            'email' => 'dina@example.com',
        ]);
    }

    public function test_gagal_membuat_pengguna_jika_data_kosong(): void
    {
        $this->postJson('/api/users', [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors([
                'name',
                'email',
                'password',
            ]);
    }

    public function test_gagal_membuat_pengguna_jika_email_tidak_valid(): void
    {
        $this->postJson('/api/users', [
            'name' => 'Dina Safitri',
            'email' => 'bukan-email',
            'password' => 'password123',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('email');
    }

    public function test_dapat_memperbarui_pengguna(): void
    {
        $user = User::factory()->create();

        $this->putJson("/api/users/{$user->id}", [
            'name' => 'Nama Diperbarui',
            'email' => $user->email,
        ])
            ->assertOk()
            ->assertJson([
                'name' => 'Nama Diperbarui',
            ]);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Nama Diperbarui',
        ]);
    }

    public function test_dapat_menghapus_pengguna(): void
    {
        $user = User::factory()->create();

        $this->deleteJson("/api/users/{$user->id}")
            ->assertOk();

        $this->assertDatabaseMissing('users', [
            'id' => $user->id,
        ]);
    }
}
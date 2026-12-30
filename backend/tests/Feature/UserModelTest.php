<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class UserModelTest extends TestCase
{
    use RefreshDatabase;

    public function test_pengguna_baru_dapat_dibuat(): void
    {
        User::factory()->create([
            'name' => 'Dina Safitri',
            'email' => 'dina@example.com',
        ]);

        $this->assertDatabaseHas('users', [
            'email' => 'dina@example.com',
        ]);
    }

    public function test_pengguna_dapat_dicari_dengan_id(): void
    {
        $user = User::factory()->create();

        $foundUser = User::find($user->id);

        $this->assertNotNull($foundUser);
        $this->assertEquals($user->email, $foundUser->email);
    }

    public function test_data_pengguna_dapat_diperbarui(): void
    {
        $user = User::factory()->create([
            'name' => 'Nama Lama',
        ]);

        $user->update([
            'name' => 'Nama Baru',
        ]);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Nama Baru',
        ]);
    }

    public function test_pengguna_dapat_dihapus(): void
    {
        $user = User::factory()->create();

        $user->delete();

        $this->assertDatabaseMissing('users', [
            'id' => $user->id,
        ]);
    }
}
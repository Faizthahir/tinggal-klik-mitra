# Tinggal Klik Mitra

Flutter app berbahasa Indonesia khusus **mitra/pemilik kos**. Aplikasi menyediakan satu jenis akun, yaitu mitra dengan role database `kos_owner`; tidak ada beranda pencari kos, akun penghuni, atau pilihan role. Supabase adalah backend default. Repositori demo hanya aktif jika `USE_MOCK_DATA=true` diberikan secara eksplisit.

## Menjalankan mode demo

```powershell
flutter pub get
flutter run --dart-define=USE_MOCK_DATA=true
```

Mode demo hanya untuk pengembangan lokal. Berikan `--dart-define=USE_MOCK_DATA=true` secara eksplisit. Gunakan email apa saja dan kata sandi minimal enam karakter; sesi mock tersimpan lokal sampai logout.

## Menyiapkan Supabase lokal

1. Install Supabase CLI dan Docker Desktop.
2. Jalankan `supabase start`, lalu `supabase db reset` untuk menerapkan migrasi dan seed.
3. Atur Auth email confirmation, redirect URL OAuth, dan provider Google di Supabase Dashboard.
4. Untuk memakai backend Tinggal Klik Kos, gunakan URL dan publishable key dari proyek Supabase yang sama dengan aplikasi utama. File `supabase.local.json` di root proyek sudah memakai project ref tersebut dan diabaikan Git.

Jalankan aplikasi dengan:

```powershell
flutter run --dart-define-from-file=supabase.local.json --dart-define=USE_MOCK_DATA=false
```

`SUPABASE_URL` harus berupa URL dasar proyek (`https://<project-ref>.supabase.co`, tanpa `/rest/v1/`). `SUPABASE_PUBLISHABLE_KEY` dapat dipakai langsung; aplikasi juga menerima nama lama `SUPABASE_ANON_KEY`. Kedua format key tersebut harus berasal dari proyek Supabase yang sama.

Jangan masukkan `service_role` key ke Flutter. Pendaftaran mengirim metadata `display_name` dan `role=kos_owner`; trigger Auth membuat baris `profiles`. Aplikasi membaca `profiles.id`, `display_name`, `role`, dan `owner_verified`. Skema serta data Supabase Tinggal Klik Kos tetap menjadi sumber data bersama.

Backend pada `backend.zip` mendefinisikan kontrak database aplikasi utama. Ikuti `backend/supabase/mitra-integration.md`: bila constraint role lama belum mengenal `kos_owner`, terapkan `002_roles.sql`; terapkan `003_sync_security.sql`, lalu `004_two_apps_roles.sql` pada project Supabase bersama. Ini menyiapkan trigger profil, RLS, status, dan kolom sinkronisasi yang digunakan kedua aplikasi. Jangan jalankan schema baru yang membuat tabel duplikat.

Untuk mengaktifkan pencatatan pengeluaran di aplikasi Mitra, jalankan `supabase/compat/owner_expenses.sql` setelah migrasi backend di atas. Skrip itu hanya menambahkan tabel pengeluaran milik kos dan RLS; pemasukan tetap dihitung dari invoice backend berstatus `paid`.

Jangan jalankan `supabase db reset` atau deploy migrasi standalone Mitra ke proyek produksi Tinggal Klik Kos. Aplikasi Mitra membaca tabel bersama `kos_listings`, `kos_rooms`, `bookings`, dan `profiles` sesuai kontrak backend.

## Migrasi dan fungsi server

- `supabase/compat/mitra_auth_profile_trigger.sql`: alternatif trigger profil saja untuk diagnosis lokal; panduan integrasi backend dan migrasi sinkronisasi proyek utama menjadi acuan.
- `supabase/migrations/`, `supabase/seed.sql`, dan Edge Functions pada repo Mitra adalah paket standalone dan tidak menggantikan migrasi backend proyek utama.

Google Maps memerlukan API key tersendiri. Peta tidak dipakai di ruang kerja mitra saat ini.


## Data dan batas demo

Ruang kerja mitra membaca `profiles`, `kos_listings`, `kos_rooms`, `bookings`, `chat_messages`, dan `invoices` untuk akun yang sedang masuk. Mitra dapat memperbarui profil kos, mengelola kamar dan statusnya, menanggapi reservasi, melihat penghuni dari booking `accepted`, mencetak daftar penghuni/laporan PDF, melihat pemasukan dari invoice `paid`, mencatat pengeluaran, dan mengirim chat pada booking.

Listing baru berstatus `pending`; kamar baru berstatus `available`; respons reservasi menggunakan status backend `accepted` atau `rejected`. Data pengeluaran memakai tabel tambahan `owner_expenses` yang dibuat oleh skrip kompatibilitas di atas.

## Uji logika

```powershell
flutter test
flutter analyze
supabase test db
```

Tes `BillingMath`, rekomendasi, serta kontrak akses RLS tersedia di `test/` dan `supabase/tests/rls_contract.sql`.

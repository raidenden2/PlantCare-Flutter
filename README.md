# Perawatan Tanaman (Flutter Web)

1. Ekstrak ZIP.
2. Buka folder `perawatan_tanaman` di VS Code.
3. Pastikan Flutter SDK tersedia (`flutter doctor`).
4. Jalankan di terminal:
   ```bash
   flutter pub get
   flutter run -d chrome
   ```

Fitur: CRUD tanaman, interval penyiraman, perhitungan musim hujan November–Maret (interval x 1,5 dibulatkan ke atas), daftar perlu disiram/terlambat, tombol sudah disiram, dan riwayat.
Data disimpan secara lokal di browser melalui SharedPreferences. Belum sinkron ke perangkat lain/server. Notifikasi lokal pagi hari belum termasuk versi web; dapat ditambahkan pada tahap Android.

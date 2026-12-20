# Pixel Platformer (Godot 4.2+)

Aset: Kenney Pixel Platformer (CC0).

## Cara menjalankan
1. Buka Godot 4.2 atau lebih baru, klik Import, pilih file `project.godot`.
2. Tunggu Godot selesai mengimpor aset (hanya sekali), lalu tekan F5.

## Kontrol
- Panah / A D : jalan
- Spasi / W / Panah atas : lompat (tahan = lebih tinggi)

## Aturan
- Kumpulkan koin (1) dan permata (5). Menginjak musuh +1.
- Ambil kunci emas di platform tinggi, lalu masuk pintu di ujung kanan = menang.
- 3 nyawa. Kena musuh/duri atau jatuh ke air = nyawa berkurang. Habis = game over.

## Struktur
- `main.tscn` + `scripts/main.gd` : level (data map di `build_map`), HUD, aturan menang/kalah
- `scripts/player.gd` : gerak dan lompat
- `scripts/enemy.gd` : slime, robot duri, kelelawar

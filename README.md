# Lega (Lega Cleaner for iOS)

[![CI & Release](https://github.com/zixew/lega/actions/workflows/ci_release.yml/badge.svg)](https://github.com/zixew/lega/actions/workflows/ci_release.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: iOS 17+](https://img.shields.io/badge/iOS-17.0%2B-lightgrey.svg)](https://developer.apple.com/ios/)

**Lega** adalah aplikasi pembersih memori iPhone native SwiftUI yang elegan, cerdas, dan memprioritaskan privasi 100% lokal di perangkat (Zero Cloud Dependency). Dirancang dengan estetika *Biru Laut Dalam*, microinteractions dinamis, dan kontrol pembersihan transparan tanpa paywall.

---

## 🌊 Karakteristik & Desain
- **Palet Biru Laut Dalam**:
  - Background: `#0F2E4A` (Dark) / `#E8F4FD` (Light)
  - Surface: `#163754` & `#1C4268`
  - Accent: `#3DBAFF` (Cyan Blue)
- **Animasi & Interaksi**:
  - Ring persentase dinamis dengan visualisasi porsi memori yang dapat dibebaskan.
  - Haptic feedback pada setiap interaksi penting.
  - Animasi berurutan (*staggered appearance*) dan dukungan penuh `prefers-reduced-motion`.

---

## 🛠️ Fitur Unggulan
1. **Sapu (Sweep)**:
   - Deteksi foto buram / goyang (*Laplacian variance analysis*).
   - Deteksi tangkapan layar & rekaman layar usang.
   - Deteksi foto gelap / *underexposed* (*Luminance sampling*).
   - Pengelompokan foto serupa / duplikat menggunakan Apple Vision Feature Prints.
2. **Tata (Organize)**:
   - Pengelompokan foto otomatis berdasarkan kategori subjek (Orang, Hewan, Makanan, Alam/Wisata, Dokumen).
   - Filter foto sensitif yang dikecualikan dari pemindaian.
3. **Alat Tambahan (Tools)**:
   - Kompresi video hemat memori.
   - Konversi Live Photo menjadi foto still.
   - Deteksi dan penggabungan kontak duplikat / kontak kosong.
   - Pembersihan kalender & pengingat lama.
4. **Brankas (Vault)**:
   - Penyimpanan foto terenkripsi lokal dengan proteksi Face ID / Passcode.
   - Perlindungan anti brute-force: lockout otomatis 30 detik setelah 3 kali kegagalan.
   - Pengecualian dari backup iCloud demi privasi maksimal.
5. **Riwayat & Tren**:
   - Visualisasi sparkline tren kapasitas memori yang dibersihkan.

---

## 🚀 Instalasi & Sideloading

Setiap rilis Git Tag (misal `v1.0.0`) secara otomatis memicu GitHub Actions untuk memvalidasi test suite dan menghasilkan file `.ipa` di tab [Releases](https://github.com/zixew/lega/releases).

### Cara Instalasi IPA:
- **TrollStore** (iOS 15.0 - 17.0): Download IPA langsung dan buka di TrollStore.
- **AltStore / SideStore**: Import file IPA melalui AltServer atau SideStore di perangkat Anda.
- **Sideloadly / Xcode**: Drag & drop IPA untuk re-sign dengan Apple ID pribadi Anda.

---

## 🧑‍💻 Pengembangan Lokal

```bash
# Clone repository
git clone https://github.com/zixew/lega.git
cd lega

# Generate Xcode project via XcodeGen
brew install xcodegen
xcodegen generate

# Buka project
open Lega.xcodeproj
```

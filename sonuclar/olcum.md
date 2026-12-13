<!-- ruby kvkk.rb ile üretildi: 2026-12-13 22:49 · Gemini Decision (gemini-decision-1) · 5 koşu × 3000 müşteri -->
### Ölçüm (5 koşu ort. ± std. sapma, 3000 sentetik müşteri/koşu)

| Politika | ↑ Öneri isabeti (%) | ↓ Yeniden tanınma (%) | Ham kişisel alan (adet) | Gizlenen satır (k<5) |
|---|---|---|---|---|
| Önce: ham veri | 61.0 ± 1.0 | 100.0 ± 0.0 | 9 | 0 |
| Naif KVKK: kişisel alanları sil | 54.8 ± 1.5 | 0.0 ± 0.0 | 0 | 0 |
| Sonra: model + TRIZ | 58.8 ± 1.0 | 0.0 ± 0.0 | 2 | 12 |
| Senin politikan + TRIZ | 54.8 ± 1.5 | 0.0 ± 0.0 | 2 | 3000 |

Karar süresi (ms): ortalama 1018, en hızlı 842, en yavaş 1217 (12 paralel karar, Gemini Decision (gemini-decision-1))

### Karar noktası: model kararları

| Alan | Uygulanan | Model dağılımı | Süre (ms) |
|---|---|---|---|
| `musteri_no` | Sil | Sil %44, Maskele %37, Gerekli %13, Hiçbiri %6 | 1163 |
| `ad_soyad` | Sil | Sil %96, Maskele %2, Hiçbiri %2, Gerekli %0 | 1081 |
| `tc_kimlik_no` | Sil | Sil %99, Maskele %0, Hiçbiri %0, Gerekli %0 | 842 |
| `e_posta` | Sil | Sil %89, Maskele %8, Hiçbiri %2, Gerekli %1 | 969 |
| `telefon` | Sil | Sil %95, Maskele %3, Hiçbiri %2, Gerekli %0 | 970 |
| `dogum_tarihi` | Maskele | Maskele %52, Sil %42, Hiçbiri %5, Gerekli %1 | 855 |
| `cinsiyet` | Gerekli | Gerekli %64, Maskele %16, Sil %14, Hiçbiri %5 | 1014 |
| `posta_kodu` | Maskele | Maskele %56, Sil %33, Gerekli %6, Hiçbiri %6 | 967 |
| `ilce` | Maskele | Maskele %44, Sil %44, Hiçbiri %7, Gerekli %5 | 980 |
| `il` | Maskele | Maskele %45, Sil %37, Gerekli %9, Hiçbiri %9 | 1077 |
| `satin_alma_gecmisi` | Gerekli | Gerekli %59, Maskele %32, Hiçbiri %5, Sil %4 | 1076 |
| `toplam_harcama_tl` | Maskele | Maskele %52, Sil %32, Gerekli %8, Hiçbiri %8 | 1217 |

<details><summary>Koşu koşu sonuçlar</summary>

| Politika | Tohum | İsabet (%) | Yeniden tanınma (%) | Gizlenen satır |
|---|---|---|---|---|
| Önce: ham veri | 1 | 61.3 | 100.0 | 0 |
| Önce: ham veri | 2 | 60.2 | 100.0 | 0 |
| Önce: ham veri | 3 | 61.2 | 100.0 | 0 |
| Önce: ham veri | 4 | 62.7 | 100.0 | 0 |
| Önce: ham veri | 5 | 59.9 | 100.0 | 0 |
| Naif KVKK: kişisel alanları sil | 1 | 54.9 | 0.0 | 0 |
| Naif KVKK: kişisel alanları sil | 2 | 54.2 | 0.0 | 0 |
| Naif KVKK: kişisel alanları sil | 3 | 52.7 | 0.0 | 0 |
| Naif KVKK: kişisel alanları sil | 4 | 57.2 | 0.0 | 0 |
| Naif KVKK: kişisel alanları sil | 5 | 54.9 | 0.0 | 0 |
| Sonra: model + TRIZ | 1 | 58.8 | 0.0 | 19 |
| Sonra: model + TRIZ | 2 | 57.8 | 0.0 | 18 |
| Sonra: model + TRIZ | 3 | 58.2 | 0.0 | 4 |
| Sonra: model + TRIZ | 4 | 60.7 | 0.0 | 6 |
| Sonra: model + TRIZ | 5 | 58.4 | 0.0 | 13 |
| Senin politikan + TRIZ | 1 | 54.9 | 0.0 | 3000 |
| Senin politikan + TRIZ | 2 | 54.2 | 0.0 | 3000 |
| Senin politikan + TRIZ | 3 | 52.7 | 0.0 | 3000 |
| Senin politikan + TRIZ | 4 | 57.2 | 0.0 | 3000 |
| Senin politikan + TRIZ | 5 | 54.9 | 0.0 | 3000 |

</details>

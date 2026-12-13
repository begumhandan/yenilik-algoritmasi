# Vaka 21: Kişiselleştirme ↔ KVKK — öneri motoru için müşteri verisini azaltmak

**YZM379 · Ödev uzatması (7 Aralık 2026) · Begüm Handan Demir** · `ruby kvkk.rb`

## Vaka kartı

| | |
|---|---|
| **Vaka** | Bir e-ticaret sitesi, CRM'deki müşteri kaydından "bir sonraki alışverişte hangi kategori?" önerisi yapmak istiyor. |
| **Kim acı çekiyor?** | Müşteri (veri sızarsa kim olduğu bulunur), şirket (KVKK m.4 veri minimizasyonu, m.12 veri güvenliği yükümlülüğü), öneri ekibi (veri azalınca isabet düşer) |
| **↑ İyileşen** | **Öneri isabeti (%)**: müşterinin gizli "sonraki alışverişi", önerilen ilk 3 kategori içinde mi? |
| **↓ Bozulan** | **Yeniden tanınma oranı (%)**: sızmış bir listeyle eşleştirme saldırısında tek ve doğru eşleşen müşteri oranı · **Ham kişisel alan (adet)** |
| **TRIZ** | **#2 Çıkarma**: doğum tarihinden yalnızca yaş aralığını, ilçeden yalnızca ili çıkar · **#24 Aracı**: ham CRM ile öneri motoru arasına HMAC takma ad + genelleştirme katmanı koy · **Koşulda ayırma**: yarı tanımlayıcıları yalnızca *k < 5* kişilik gruplarda gizle |
| **Jev karar noktası** | Her müşteri alanı için: *"Bu alan kategori önerisi için nasıl işlenmeli?"* → **[Gerekli, Maskele, Sil, Hiçbiri]**. 12 alan, 12 paralel karar. Modele **değer gönderilmez**, yalnızca alan adı, biçim ve amaç gider. |

**Neden bu ilkeler?** Veriyi olduğu gibi tutmak gizliliği bozuyor (e-posta tek başına herkesi tanıtıyor). Kişisel alanların hepsini silmek ("naif KVKK") ise öneri motorunun ihtiyaç duyduğu yaş ve konum sinyalini de yok ediyor. Oysa öneri motorunun ihtiyacı, kişiyi tanımlayan **değer** değil, o değerin taşıdığı **özellik** (doğum tarihi değil yaş grubu, ilçe değil bölge). TRIZ #2 bu özelliği ayırıp çıkarıyor, #24 bunu ara bir katmanda yapıyor; koşulda ayırma ise ek gizlemeyi yalnızca riskli küçük gruplara uyguluyor.

## Öncesi / sonrası ölçüm

<!-- OLCUM_BASLANGIC -->
<!-- ruby kvkk.rb ile üretildi: 2026-12-13 22:49 · Gemini Decision (gemini-decision-1) · 5 koşu × 3000 müşteri -->
**Ölçüm (5 koşu ort. ± std. sapma, 3000 sentetik müşteri/koşu)**

| Politika | ↑ Öneri isabeti (%) | ↓ Yeniden tanınma (%) | Ham kişisel alan (adet) | Gizlenen satır (k<5) |
|---|---|---|---|---|
| Önce: ham veri | 61.0 ± 1.0 | 100.0 ± 0.0 | 9 | 0 |
| Naif KVKK: kişisel alanları sil | 54.8 ± 1.5 | 0.0 ± 0.0 | 0 | 0 |
| Sonra: model + TRIZ | 58.8 ± 1.0 | 0.0 ± 0.0 | 2 | 12 |
| Senin politikan + TRIZ | 54.8 ± 1.5 | 0.0 ± 0.0 | 2 | 3000 |

Karar süresi (ms): ortalama 1018, en hızlı 842, en yavaş 1217 (12 paralel karar, Gemini Decision (gemini-decision-1))

**Karar noktası: modelin her alan için kararı**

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

**Sonuç:**
- **Çelişki ölçüldü.** Ham veride isabet %61,0, ama yeniden tanınma %100 (e-posta ve TC tek başına yetiyor). Kişisel alanların hepsi silinince ("naif KVKK") yeniden tanınma %0'a iniyor, isabet de %54,8'e düşüyor.
- **TRIZ ile çözüm:** Model + TRIZ politikası yeniden tanınmayı **%100 → %0**'a, ham kişisel alanı **9 → 2**'ye indirirken isabetten yalnızca **2,2 puan** kaybetti (%61,0 → %58,8). Naif silmenin kaybettirdiği 6,2 puanın yaklaşık üçte ikisi geri kazanıldı.
- **Koşulda ayırma nokta atışı çalıştı:** Her koşuda 3 000 satırın yalnızca 4–19'u (≈%0,4) ek gizleme gerektirdi.
- **Oyundaki ders:** Benim politikamda doğum tarihi **ham** bırakıldı. Tam doğum tarihi neredeyse herkesi benzersiz yaptığı için k<5 koruması **3 000 satırın hepsinde** yarı tanımlayıcıları gizledi. Gizlilik korundu (%0), ama isabet naif silme düzeyine (%54,8) düştü. "Ham tut" kararı kişiselleştirmeye de yaramadı.
- **Karar süresi:** Gemini Decision, 12 alanı paralel olarak ortalama ~1 sn'de (842–1217 ms, ağ dahil) kararlaştırdı.
<!-- OLCUM_BITIS -->

Ölçüm nasıl yapılıyor?
- **Veri:** Her koşuda farklı tohumla 3 000 sentetik müşteri üretiliyor. Gerçek kişi verisi yok; TC numaraları bilerek geçersiz, e-postalar ayrılmış `.test` alan adında.
- **İsabet:** Öneri motoru yalnızca yayımlanan (maskelenmiş) veriyi görüyor ve geçmiş + yaş + konum + cinsiyet eğilimlerinden ilk 3 kategoriyi öneriyor.
- **Saldırı:** Saldırgan müşterilerin %20'sinin ad, TC, e-posta, telefon, doğum tarihi, cinsiyet, posta kodu, ilçe ve il bilgisini biliyor. Yayımlanan veride kendi hesaplayabildiği alanlarla eşleştirme yapıyor. Takma adı (HMAC) çözemiyor; genelleştirmeyi ise kendisi de yapabiliyor. Tek ve doğru eşleşme yeniden tanınma sayılıyor.
- Tüm politikalar **aynı 5 evrende** ölçülüyor (eşleştirilmiş koşu). Tablodaki değerler ortalama ± standart sapma.

## Çalıştırma

```bash
export GEMINI_API_KEY="..."        # PowerShell: $env:GEMINI_API_KEY="..."   (ya da OPENROUTER_API_KEY → Jev)
ruby kvkk.rb                       # canlı demo: sen ve model her alana karar verir → ölçüm → karne
ruby kvkk.rb --otomatik            # yalnızca model kararları + 5 koşuluk ölçüm
ruby kvkk.rb --kosu 10 --adet 5000 # daha uzun ölçüm
rake test                          # 78 Minitest, ağa çıkmaz (sahte model)
```

Ekranda her kararın süresi (ms) görünür. Model **"Hiçbiri"** derse ya da yanıt vermezse program o alan için cevap uydurmaz: alanı yayımlamaz ve "insan onayı bekliyor" diye raporlar.

**Oyunlaştırma:** Model düşünürken sen de her alan için `g/m/s/h` girersin. Karnede kararların modelinkilerle karşılaştırılır (modelin 1. tercihi 0 ceza, 2. tercihi 2 ceza…). Ardından **senin politikan da aynı 5 evrende ölçülür**. Rozetler: *Veri Minimalisti*, *Modeli Geçtin*, *Refleks Ortağı*; yeniden tanınma %5'i geçerse *KVKK Kırmızı Kart* (+10 ceza).

## Yapamadıklarım

- **Gerçek veri yok.** Müşteri evreni ve tercih modeli (yaş, cinsiyet, ilçe ve kişisel zevk etkileri) benim kurduğum bir simülasyon. İsabet rakamları bu evrene özgü; gerçek bir e-ticaret verisinde farklı çıkabilir.
- **Saldırgan modeli dar.** Yalnızca kimlik ve demografi bilen bir bağlantı saldırısı ölçüldü. Kişinin alışveriş geçmişini bilen bir saldırgan (Netflix ödülü tipi saldırı) modellenmedi. Satın alma geçmişi "gerekli" kaldığında bu risk tabloda görünmüyor.
- **Gizlilik ölçütü k-anonimlik düzeyinde.** l-çeşitlilik ya da diferansiyel gizlilik uygulanmadı.
- **Model kararlarının tutarlılığı ölçülmedi.** Aynı alana tekrar sorulduğunda aynı kararın gelip gelmediği test edilmedi; ölçüm tek bir karar setine dayanıyor.
- **Hukuki değerlendirme değil.** Bu bir mühendislik simülasyonu; bir veri işleme faaliyetinin KVKK'ya uygunluğu hukuki görüş gerektirir.
- **Ölçüm Gemini Decision ile yapıldı, Jev ile değil.** Jev istemcisi hazır ve testli, ama OpenRouter kredi gerektirdiği için koşturulmadı. Karar süresi Türkiye'den ağ dahil ~1 sn; Jev'in duyurulan 100–250 ms'si burada doğrulanmadı.
- Ruby 3.4 kendi ortamımda kurulamadı. Testler Ruby 3.3 ve 4.0.7 (Windows) üzerinde çalıştırıldı; `.ruby-version` 3.4.

## Proje yapısı

```
kvkk.rb                    giriş noktası (bu vaka)
data/kvkk_secenekler.yml   Jev karar noktasının sorusu ve seçenekleri (Gerekli/Maskele/Sil/Hiçbiri)
data/kvkk_maskeleme.yml    TRIZ #24 Aracı katmanının stratejileri, kişisel alanlar, k eşiği
data/kvkk_sentetik.yml     sentetik evren: kategoriler, il/ilçeler, ad listeleri
lib/kvkk/sentetik.rb       tohumlu müşteri üreteci + gizli tercih modeli
lib/kvkk/bicim.rb          değeri göstermeden sütun biçimini tarif eder (modele giden tek bilgi)
lib/kvkk/karar.rb          her alan için paralel karar (Thread), "Hiçbiri" → karar yok
lib/kvkk/maskeleyici.rb    TRIZ #2 + #24 + koşulda ayırma (k<5 bastırma)
lib/kvkk/oneri.rb          kişiselleştirme motoru (↑ isabet)
lib/kvkk/saldiri.rb        yeniden tanınma saldırısı (↓ gizlilik)
lib/kvkk/olcum.rb          eşleştirilmiş 5+ koşu, ortalama ± sapma
lib/kvkk/karne.rb          ceza, seviye, rozet
lib/yenilik/istemciler/    Gemini Decision ve Jev için Net::HTTP istemcileri (önceki ödevden)
test/kvkk_test.rb          ağsız Minitest: karar ayrıştırma, Hiçbiri, maskeleme, saldırı, ölçüm
```

Kurallar ve komutlar için [AGENTS.md](AGENTS.md) (`CLAUDE.md` → `AGENTS.md` sembolik bağ). Önceki ödevin (genel TRIZ akışı, `ruby yenilik.rb`) açıklaması: [docs/yenilik-algoritmasi.md](docs/yenilik-algoritmasi.md).

**Atıf:** Jev + TRIZ fikri: YZM379, Dr. Nurettin ŞENYER. Okuma: K. Rea, *TRIZ and Software — 40 Principle Analogies* (2001); D. Mann, *TRIZ For Software?* (2004).

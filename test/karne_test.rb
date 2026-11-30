# frozen_string_literal: true

require_relative "test_helper"

class KarneTest < Minitest::Test
  include TestYardimcilari

  Karne = Yenilik::Karne

  def adim(kullanici, model, ad: "Adım 3b (Çözüm)")
    Karne::Adim.new(ad:, kullanici:, model:, secenekler: [])
  end

  def test_modelin_en_guclusunu_secmek_sifir_ceza
    satir = Karne.satir(adim(:onbellekleme, sonuc(:onbellekleme, { onbellekleme: 0.8, paralellestirme: 0.15, diger: 0.05 })))

    assert satir.puanlandi
    assert_equal 0, satir.ceza
    assert_equal 80, satir.uyum
    assert_match(/tam isabet/, satir.not_metni)
  end

  def test_odevdeki_ornek_ikinci_guclu_iki_ceza
    model = sonuc(:onbellekleme, { onbellekleme: 0.8, paralellestirme: 0.15, diger: 0.05 })
    satir = Karne.satir(adim(:paralellestirme, model))

    assert_equal 2, satir.ceza
    assert_equal 15, satir.uyum
    assert_equal "Model %80 Önbellekleme / ön hesaplama dedi (2. güçlü: %15 Paralelleştirme). " \
                 "Sen Paralelleştirme dedin → 2 ceza puanı.", satir.not_metni
  end

  def test_ceza_siraya_gore_artar_ve_bes_ile_sinirlanir
    olasiliklar = { onbellekleme: 0.4, paralellestirme: 0.2, asenkron_kuyruk: 0.15, otomasyon: 0.1,
                    soyutlama: 0.08, toplu_isleme: 0.05, katmanlama: 0.02 }
    model = sonuc(:onbellekleme, olasiliklar)

    assert_equal 3, Karne.satir(adim(:asenkron_kuyruk, model)).ceza
    assert_equal 5, Karne.satir(adim(:katmanlama, model)).ceza
  end

  def test_modelin_olasilik_vermedigi_secim_maksimum_ceza
    model = sonuc(:onbellekleme, { onbellekleme: 0.9, diger: 0.1 })

    assert_equal Karne::MAKS_CEZA, Karne.satir(adim(:katmanlama, model)).ceza
  end

  def test_model_yanitsizsa_adim_puanlanmaz
    model = Yenilik::KararSonucu.yanitsiz(saglayici: "x", mesaj: "Bağlantı hatası")
    satir = Karne.satir(adim(:onbellekleme, model))

    refute satir.puanlandi
    assert_equal 0, satir.ceza
    assert_match(/yanıt vermedi/, satir.not_metni)
  end

  def test_model_diger_derse_fail_closed_uyarisi_verilir_ve_puanlanmaz
    model = sonuc(:diger, { diger: 0.7, onbellekleme: 0.2, paralellestirme: 0.1 })

    assert_equal :belirsiz, model.durum
    satir = Karne.satir(adim(:onbellekleme, model))

    refute satir.puanlandi
    assert_match(/hiçbirini uygun bulmadı/, satir.not_metni)
  end

  def test_dusuk_guven_puanlanir_ama_uyarilir
    model = sonuc(:onbellekleme, { onbellekleme: 0.3, paralellestirme: 0.28, asenkron_kuyruk: 0.22, diger: 0.2 })

    assert_equal :dusuk_guven, model.durum
    satir = Karne.satir(adim(:paralellestirme, model))

    assert satir.puanlandi
    assert_equal 2, satir.ceza
    assert_match(/model emin değildi, en güçlü seçenek yalnızca %30/, satir.not_metni)
  end

  def test_seviyeler_usta_kalfa_cirak_yamak
    assert_equal "Usta", Karne.seviye(0)
    assert_equal "Kalfa", Karne.seviye(3)
    assert_equal "Çırak", Karne.seviye(4)
    assert_equal "Çırak", Karne.seviye(7)
    assert_equal "Yamak", Karne.seviye(8)
    assert_equal "Yamak", Karne.seviye(15)
  end

  def test_degerlendir_toplam_ve_rozetler
    adimlar = [
      adim(:performans, sonuc(:performans, { performans: 0.7, bellek: 0.2, diger: 0.1 }), ad: "Adım 2 (Problem)"),
      adim(:bellek, sonuc(:bellek, { bellek: 0.6, maliyet: 0.3, diger: 0.1 }), ad: "Adım 3a (Çelişki)"),
      adim(:onbellekleme, sonuc(:onbellekleme, { onbellekleme: 0.8, toplu_isleme: 0.2 }))
    ]
    sonuc = Karne.degerlendir(adimlar)

    assert_equal 0, sonuc.toplam_ceza
    assert_equal "Usta", sonuc.seviye
    assert_equal 3, sonuc.puanlanan_adim_sayisi
    assert(sonuc.rozetler.any? { |r| r.start_with?("Refleks Ortağı") })
    assert(sonuc.rozetler.any? { |r| r.start_with?("Çelişki Avcısı") })
    assert_equal 200, sonuc.ortalama_model_ms
  end

  def test_fail_closed_bekcisi_rozeti
    model = sonuc(:diger, { diger: 0.8, onbellekleme: 0.2 })
    sonuc = Karne.degerlendir([adim(:diger, model)])

    assert(sonuc.rozetler.any? { |r| r.start_with?("Fail-Closed Bekçisi") })
    assert_equal 1, sonuc.uyarilar.size
  end

  def test_siralama_esitlikte_kararli
    model = sonuc(:bellek, { performans: 0.4, bellek: 0.4, diger: 0.2 })

    assert_equal [[:bellek, 0.4], [:performans, 0.4], [:diger, 0.2]], model.siralama
    assert_equal 1, model.sira(:bellek)
    assert_nil model.sira(:maliyet)
  end
end

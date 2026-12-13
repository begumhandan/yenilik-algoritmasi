# frozen_string_literal: true

require_relative "test_helper"
require "tmpdir"
require_relative "../lib/kvkk"

module KvkkYardimci
  ALANLAR = Kvkk::Sentetik::SUTUNLAR

  def sonuc(secim, olasiliklar)
    Yenilik::KararSonucu.olustur(secim:, olasiliklar:, guven: olasiliklar.fetch(secim), sure_ms: 150,
                                 saglayici: "Sahte (test)")
  end

  def hepsi(karar) = ALANLAR.to_h { |a| [a, karar] }

  def triz_kararlari
    hepsi(:sil).merge("musteri_no" => :gerekli, "satin_alma_gecmisi" => :gerekli,
                      "dogum_tarihi" => :maskele, "ilce" => :maskele, "il" => :maskele, "cinsiyet" => :maskele)
  end

  def maskeleyici = Kvkk::Maskeleyici.new(takma_ad_anahtari: "test-anahtari")

  def evren(adet: 1500, tohum: 1) = Kvkk::Sentetik.uret(adet:, tohum:)
end

class KvkkVeriTest < Minitest::Test
  def test_secenekler_data_altindan_gelir_ve_hicbiri_icerir
    anahtarlar = Kvkk::Veri.secenekler.map(&:anahtar)

    assert_equal %i[gerekli maskele sil hicbiri], anahtarlar
  end

  def test_her_sutunun_maskeleme_stratejisi_var
    stratejiler = Kvkk::Veri.maskeleme.fetch(:stratejiler)

    Kvkk::Sentetik::SUTUNLAR.each { |alan| assert stratejiler.key?(alan), "#{alan} için strateji yok" }
  end
end

class KvkkSentetikTest < Minitest::Test
  include KvkkYardimci

  def test_ayni_tohum_ayni_evren
    assert_equal evren(adet: 50).satirlar, evren(adet: 50).satirlar
    refute_equal evren(adet: 50, tohum: 1).satirlar, evren(adet: 50, tohum: 2).satirlar
  end

  def test_tc_numarasi_11_hane_ve_bilerek_gecersiz
    evren(adet: 200).satirlar.each do |satir|
      haneler = satir.fetch("tc_kimlik_no").chars.map { |c| Integer(c, 10) }

      assert_equal 11, haneler.size
      tekler = haneler.values_at(0, 2, 4, 6, 8).sum
      ciftler = haneler.values_at(1, 3, 5, 7).sum
      onuncu = ((tekler * 7) - ciftler) % 10
      gecerli_son = (haneler.first(9).sum + onuncu) % 10
      refute_equal gecerli_son, haneler.last, "gerçek bir TC algoritmasına uyan numara üretilmemeli"
    end
  end

  def test_eposta_ayrilmis_test_alanadinda
    assert(evren(adet: 100).satirlar.all? { |s| s.fetch("e_posta").end_with?("@ornek.test") })
  end
end

class KvkkKararTest < Minitest::Test
  include KvkkYardimci

  def test_model_secimi_politikaya_donusur
    assert_equal :maskele, Kvkk::Karar.politika(sonuc(:maskele, { maskele: 0.8, sil: 0.15, hicbiri: 0.05 }))
  end

  def test_hicbiri_cevap_uydurmaz
    karar = sonuc(:hicbiri, { hicbiri: 0.7, maskele: 0.2, sil: 0.1 })

    assert_equal :belirsiz, karar.durum
    assert_equal :karar_yok, Kvkk::Karar.politika(karar)
  end

  def test_yanit_yoksa_karar_yok
    karar = Yenilik::KararSonucu.yanitsiz(saglayici: "x", mesaj: "API 503")

    assert_equal :karar_yok, Kvkk::Karar.politika(karar)
  end

  def test_modele_deger_gonderilmez_yalnizca_alan_adi_ve_bicim
    istemci = SahteIstemci.new
    veri = evren(adet: 30)
    Kvkk::Karar.baslat(istemci, veri.satirlar, %w[e_posta dogum_tarihi]).each_value(&:value)

    gonderilen = istemci.cagrilar.map(&:durum_metni).join("\n")
    assert_match(/Alan adı: e_posta/, gonderilen)
    assert_match(/Biçim: e-posta adresi/, gonderilen)
    veri.satirlar.each do |satir|
      refute_includes gonderilen, satir.fetch("e_posta")
      refute_includes gonderilen, satir.fetch("dogum_tarihi")
    end
    assert_equal %i[gerekli maskele sil hicbiri], istemci.cagrilar.first.secenekler.map(&:anahtar)
  end

  def test_gercek_api_yanitindaki_hicbiri_cozumlenir
    govde = { "answers" => { "secim" => { "type" => "choice", "choice" => "hicbiri",
                                          "probabilities" => { "gerekli" => 0.1, "maskele" => 0.1, "sil" => 0.1, "hicbiri" => 0.7 },
                                          "confidence" => 0.7 } } }
    tasiyici = ->(*) { Yenilik::Istemciler::DecisionIstemcisi::Yanit.new(kod: "200", govde: JSON.generate(govde)) }
    istemci = Yenilik::Istemciler::GeminiIstemcisi.new(api_anahtari: "x", model: "m", url: "https://ornek.test/d", tasiyici:)
    karar = istemci.karar_ver(durum_metni: "Alan adı: x", talimat: "?", secenekler: Kvkk::Veri.secenekler)

    assert_equal :hicbiri, karar.secim
    assert_equal :karar_yok, Kvkk::Karar.politika(karar)
  end
end

class KvkkMaskeleyiciTest < Minitest::Test
  include KvkkYardimci

  SATIR = { "musteri_no" => "M000001", "ad_soyad" => "Ayşe Kaya", "tc_kimlik_no" => "12345678901",
            "e_posta" => "ayse.kaya1@ornek.test", "telefon" => "0500 123 45 67", "dogum_tarihi" => "15.03.1990",
            "cinsiyet" => "K", "posta_kodu" => "55123", "ilce" => "Atakum", "il" => "Samsun",
            "satin_alma_gecmisi" => "kitap;moda;kitap", "toplam_harcama_tl" => "2450" }.freeze

  def tek(karar_degisikligi)
    maskeleyici.uygula([SATIR], hepsi(:sil).merge(karar_degisikligi), kosulda_ayirma: false).satirlar.first
  end

  def test_takma_ad_deterministik_ve_ham_degeri_icermez
    a = tek("e_posta" => :maskele).fetch("e_posta")

    assert_equal a, tek("e_posta" => :maskele).fetch("e_posta")
    refute_includes a, "ayse"
    assert_equal 12, a.size
  end

  def test_cikarma_ilkesi_tarihten_yalnizca_yas_araligi
    assert_equal "30-39", tek("dogum_tarihi" => :maskele).fetch("dogum_tarihi")
  end

  def test_genellestirmeler
    satir = tek("posta_kodu" => :maskele, "ilce" => :maskele, "satin_alma_gecmisi" => :maskele,
                "toplam_harcama_tl" => :maskele)

    assert_equal "55xxx", satir.fetch("posta_kodu")
    assert_equal "Samsun", satir.fetch("ilce")
    assert_equal "kitap;moda", satir.fetch("satin_alma_gecmisi")
    assert_equal "2000-2999", satir.fetch("toplam_harcama_tl")
  end

  def test_sil_ve_karar_yok_alani_yayimlamaz
    yayin = maskeleyici.uygula([SATIR], hepsi(:sil).merge("il" => :karar_yok, "musteri_no" => :gerekli))

    assert_equal ["musteri_no"], yayin.satirlar.first.keys
    assert_equal ["il"], yayin.bekleyen_alanlar
  end

  def test_kosulda_ayirma_yalnizca_kucuk_gruplari_gizler
    kalabalik = Array.new(6) { SATIR }
    yalniz = SATIR.merge("il" => "Kütahya")
    kararlar = hepsi(:sil).merge("il" => :gerekli, "musteri_no" => :gerekli)
    yayin = maskeleyici.uygula(kalabalik + [yalniz], kararlar)

    assert_equal 1, yayin.bastirilan_satir
    assert_equal "*", yayin.satirlar.last.fetch("il")
    assert(yayin.satirlar.first(6).all? { |s| s.fetch("il") == "Samsun" })
  end
end

class KvkkOlcumTest < Minitest::Test
  include KvkkYardimci

  def politika(ad, kararlar, ayirma: true) = Kvkk::Olcum::Politika.new(ad:, kararlar:, kosulda_ayirma: ayirma)

  def test_celiski_olculur_ham_tanir_naif_siler_triz_ikisini_dengeler
    ozetler = Kvkk::Olcum.kos(
      [Kvkk::Olcum.ham_politika(ALANLAR), Kvkk::Olcum.naif_politika(ALANLAR), politika("triz", triz_kararlari)],
      kosu_sayisi: 5, adet: 1500, takma_ad_anahtari: "k"
    )
    ham, naif, triz = ozetler

    assert_equal 5, ham.kosular.size
    assert_in_delta 100.0, ham.ortalama(:yeniden_tanima), 0.01
    assert_in_delta 0.0, naif.ortalama(:yeniden_tanima), 0.01
    assert_operator triz.ortalama(:yeniden_tanima), :<, 1.0
    assert_operator ham.ortalama(:isabet), :>, naif.ortalama(:isabet)
    assert_operator triz.ortalama(:isabet), :>, naif.ortalama(:isabet)
    assert_equal 9, ham.kosular.first.ham_kisisel_alan
  end

  def test_gecmis_silinirse_kisisellestirme_coker
    veri = evren
    sadece_gecmis = maskeleyici.uygula(veri.satirlar, hepsi(:sil).merge("satin_alma_gecmisi" => :gerekli))
    hicbir_sey = maskeleyici.uygula(veri.satirlar, hepsi(:sil))

    assert_operator Kvkk::Oneri.isabet_orani(sadece_gecmis, veri.hedefler),
                    :>, Kvkk::Oneri.isabet_orani(hicbir_sey, veri.hedefler) + 0.1
  end

  def test_takma_ad_saldirgana_yaramaz_ham_eposta_yarar
    veri = evren(adet: 500)
    takma = maskeleyici.uygula(veri.satirlar, hepsi(:sil).merge("e_posta" => :maskele))
    ham = maskeleyici.uygula(veri.satirlar, hepsi(:sil).merge("e_posta" => :gerekli), kosulda_ayirma: false)

    assert_equal 0.0, Kvkk::Saldiri.yeniden_tanima_orani(veri.satirlar, takma, tohum: 1)
    assert_equal 1.0, Kvkk::Saldiri.yeniden_tanima_orani(veri.satirlar, ham, tohum: 1)
  end
end

class KvkkUygulamaTest < Minitest::Test
  def calistir(argv, env: {}, girdi: "")
    cikis = StringIO.new
    kod = nil
    Dir.mktmpdir do |klasor|
      Dir.chdir(klasor) do
        kod = Kvkk::Uygulama.new(argv:, env:, giris: StringIO.new(girdi), cikis:).calistir
        @rapor = File.exist?("sonuclar/olcum.md") ? File.read("sonuclar/olcum.md", encoding: "UTF-8") : nil
      end
    end
    [kod, cikis.string]
  end

  def test_anahtarsiz_fail_closed
    kod, cikti = calistir([])

    assert_equal 1, kod
    assert_match(/Fail-closed/, cikti)
  end

  def test_demo_otomatik_uctan_uca_ve_rapor
    kod, cikti = calistir(%w[--demo --otomatik --kosu 5 --adet 400])

    assert_equal 0, kod
    assert_match(/Karar süresi: ortalama/, cikti)
    assert_match(/Önce: ham veri/, cikti)
    assert_match(/Sonra: model \+ TRIZ/, cikti)
    assert_match(/5 koşu ort/, @rapor)
  end

  def test_kullanici_kararlari_karneye_girer
    girdi = "x\n#{%w[g s s s s m m s m m g s].join("\n")}\n"
    kod, cikti = calistir(%w[--demo --kosu 5 --adet 300], girdi:)

    assert_equal 0, kod
    assert_match(/g, m, s veya h gir/, cikti)
    assert_match(/Senin politikan \+ TRIZ/, cikti)
    assert_match(/Seviye:/, cikti)
  end
end

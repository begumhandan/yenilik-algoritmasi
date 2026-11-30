# frozen_string_literal: true

require_relative "test_helper"

class TurTest < Minitest::Test
  include TestYardimcilari

  def tur(istemci, girdiler)
    Yenilik::Tur.new(istemci:, ekran: sessiz_ekran, giris: StringIO.new(girdiler.join("\n") + "\n"),
                     rastgele: Random.new(42))
  end

  def test_dort_adimli_akis_ve_karne
    istemci = SahteIstemci.new
    sonuc = tur(istemci, %w[2 1 1 1]).oyna

    assert_equal Yenilik::Tur::SENARYOLAR.fetch(1), sonuc.niyet
    assert_equal 3, istemci.cagrilar.size
    assert_equal ["Adım 2 (Problem)", "Adım 3a (Çelişki)", "Adım 3b (Çözüm)"], sonuc.karne.satirlar.map(&:ad)

    # Kullanıcı her adımda listedeki ilk seçeneği, sahte model de ilk gerçek seçeneği seçti.
    istemci.cagrilar.zip(sonuc.karne.satirlar).each do |cagri, satir|
      assert_equal cagri.secenekler.first.anahtar, satir.kullanici
      assert_equal :diger, cagri.secenekler.last.anahtar, "her soruda 'diğer' seçeneği olmalı"
    end
    assert_equal 0, sonuc.karne.toplam_ceza
  end

  def test_celiski_secenekleri_iyilesen_parametreyi_icermez
    istemci = SahteIstemci.new
    sonuc = tur(istemci, %w[1 1 1 1]).oyna

    celiski_anahtarlari = istemci.cagrilar.fetch(1).secenekler.map(&:anahtar)
    refute_includes celiski_anahtarlari, sonuc.yol.fetch(:iyilesen)
  end

  def test_cozum_adaylari_matristen_gelir
    istemci = SahteIstemci.new
    sonuc = tur(istemci, %w[1 1 1 1]).oyna

    yol = sonuc.yol
    beklenen = Yenilik::CeliskiMatrisi.hucre(yol.fetch(:iyilesen), yol.fetch(:kotulesen)).ilkeler
    gelen = istemci.cagrilar.fetch(2).secenekler.map(&:anahtar) - [:diger]
    assert_equal beklenen.sort, gelen.sort
  end

  def test_problem_adiminda_diger_secilirse_en_yakini_sorulur
    istemci = SahteIstemci.new
    # Son numara = "Diğer / hiçbiri", ardından en yakın parametre olarak 1
    diger_no = (Yenilik::Katalog::PROBLEMLER.size + 1).to_s
    sonuc = tur(istemci, ["1", diger_no, "1", "1", "1"]).oyna

    assert_equal :diger, sonuc.karne.satirlar.first.kullanici
    refute_equal :diger, sonuc.yol.fetch(:iyilesen)
  end

  def test_gecersiz_numara_tekrar_sorulur
    sonuc = tur(SahteIstemci.new, %w[1 abc 99 1 1 1]).oyna

    assert_equal 3, sonuc.karne.satirlar.size
  end

  def test_kisa_niyet_reddedilir_serbest_metin_kabul_edilir
    sonuc = tur(SahteIstemci.new, ["kod", "Testlerimiz çok uzun sürüyor", "1", "1", "1"]).oyna

    assert_equal "Testlerimiz çok uzun sürüyor", sonuc.niyet
  end

  def test_girdi_biterse_iptal
    assert_raises(Yenilik::Tur::Iptal) { tur(SahteIstemci.new, %w[1 1]).oyna }
  end

  class YavasOlcer
    def initialize(sure_sn) = @sure_sn = sure_sn

    def saglayici = "Yavaş LLM (test)"

    def olc(_soru)
      sleep(@sure_sn)
      Yenilik::LlmOlcer::Olcum.new(saglayici:, sure_ms: (@sure_sn * 1000).round, karakter: 900, hata: nil)
    end
  end

  def llm_turu(olcer, sinir)
    Yenilik::Tur.new(istemci: SahteIstemci.new, ekran: sessiz_ekran, giris: StringIO.new("1\n1\n1\n1\n"),
                     llm_olcer: olcer, rastgele: Random.new(1), llm_bekleme_siniri: sinir)
  end

  def test_llm_olcumu_karneye_gelir
    olcum = llm_turu(YavasOlcer.new(0.01), 2).oyna.llm_olcumu

    assert_nil olcum.hata
    assert_equal 900, olcum.karakter
  end

  def test_llm_bekleme_siniri_asilirsa_oyun_takilmaz
    baslangic = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    olcum = llm_turu(YavasOlcer.new(5), 0.2).oyna.llm_olcumu

    assert_match(/yanıt gelmedi/, olcum.hata)
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - baslangic, :<, 2
  end

  def test_model_yanitsizsa_tur_tamamlanir_ama_puanlanmaz
    istemci = SahteIstemci.new { Yenilik::KararSonucu.yanitsiz(saglayici: "x", mesaj: "API 500") }
    sonuc = tur(istemci, %w[1 1 1 1]).oyna

    assert_equal 0, sonuc.karne.puanlanan_adim_sayisi
    assert_equal 3, sonuc.karne.uyarilar.size
  end
end

class OyunTest < Minitest::Test
  def calistir(argv:, env:, girdi: "")
    cikis = StringIO.new
    kod = Yenilik::Oyun.new(argv:, env:, giris: StringIO.new(girdi), cikis:, rastgele: Random.new(7)).calistir
    [kod, cikis.string]
  end

  def test_anahtarsiz_calistirma_fail_closed_mesaj_verir
    kod, cikti = calistir(argv: [], env: {})

    assert_equal 1, kod
    assert_match(/Fail-closed/, cikti)
    assert_match(/GEMINI_API_KEY/, cikti)
  end

  def test_demo_ile_iki_tur_ve_ozet
    kod, cikti = calistir(argv: ["--demo"], env: {}, girdi: "1\n1\n1\n1\ne\n3\n2\n2\n2\nh\n")

    assert_equal 0, kod
    assert_match(/DEMO modu/, cikti)
    assert_match(/Karne \(Tur 1\)/, cikti)
    assert_match(/Karne \(Tur 2\)/, cikti)
    assert_match(/Tüm turların özeti/, cikti)
    assert_match(/Hız notu/, cikti)
  end

  def test_yardim
    kod, cikti = calistir(argv: ["--help"], env: {})

    assert_equal 0, kod
    assert_match(/Kullanım/, cikti)
  end
end

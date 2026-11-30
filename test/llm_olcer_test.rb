# frozen_string_literal: true

require_relative "test_helper"

class LlmOlcerTest < Minitest::Test
  Olcer = Yenilik::LlmOlcer
  BASARILI = Olcer::Yanit.new(kod: "200", govde: JSON.generate(
    { "candidates" => [{ "content" => { "parts" => [{ "text" => "Önbellekleme seçilmeli çünkü..." }] } }] }
  ))

  # Sırayla verilen yanıtları döndüren sahte taşıyıcı; çağrılan modelleri kaydeder.
  def olcer(yanitlar, modeller: %w[model-a model-b])
    cagrilar = []
    tasiyici = lambda do |uri, _basliklar, _govde|
      cagrilar << uri.path[%r{models/([^:]+)}, 1]
      yanitlar.shift
    end
    [Olcer.new(tur: :gemini, api_anahtari: "x", modeller:, tasiyici:, uyuyucu: ->(_) {}), cagrilar]
  end

  def test_basarili_olcum_sure_ve_karakter_verir
    o, = olcer([BASARILI])
    olcum = o.olc("soru")

    assert_nil olcum.hata
    assert_kind_of Integer, olcum.sure_ms
    assert_equal "Önbellekleme seçilmeli çünkü...".length, olcum.karakter
  end

  def test_503_once_ayni_modeli_tekrar_dener
    o, cagrilar = olcer([Olcer::Yanit.new(kod: "503", govde: ""), BASARILI])
    olcum = o.olc("soru")

    assert_nil olcum.hata
    assert_equal %w[model-a model-a], cagrilar
  end

  def test_iki_503_sonrasi_yedek_modele_gecer
    yanitlar = [Olcer::Yanit.new(kod: "503", govde: ""), Olcer::Yanit.new(kod: "503", govde: ""), BASARILI]
    o, cagrilar = olcer(yanitlar)
    olcum = o.olc("soru")

    assert_nil olcum.hata
    assert_equal %w[model-a model-a model-b], cagrilar
    assert_match(/model-b/, olcum.saglayici)
  end

  def test_kalici_hata_tekrar_denenmez_sonraki_modele_gecer
    o, cagrilar = olcer([Olcer::Yanit.new(kod: "404", govde: ""), BASARILI])

    assert_nil o.olc("soru").hata
    assert_equal %w[model-a model-b], cagrilar
  end

  def test_hepsi_basarisizsa_programi_cokertmeden_hata_doner
    o, = olcer(Array.new(4) { Olcer::Yanit.new(kod: "503", govde: "") })
    olcum = o.olc("soru")

    assert_match(/HTTP 503; 2 model denendi/, olcum.hata)
    assert_nil olcum.sure_ms
  end

  def test_model_listesi_ortam_degiskeninden_okunur
    assert_equal %w[a b], Olcer.liste(" a , b ,")
  end
end

# frozen_string_literal: true

require_relative "test_helper"

# Gerçek API'ye çıkmadan, sahte bir taşıyıcı (HTTP katmanı) ile
# istek gövdesini ve yanıt çözümlemesini test eder.
class IstemciTest < Minitest::Test
  Istemciler = Yenilik::Istemciler
  Yanit = Istemciler::DecisionIstemcisi::Yanit
  K = Yenilik::Katalog

  SECENEKLER = [K.ilke(:onbellekleme), K.ilke(:paralellestirme), K::DIGER].freeze

  # OpenRouter/Gemini dokümanlarındaki yanıt şekli.
  BASARILI_YANIT = {
    "answers" => {
      "secim" => {
        "type" => "choice",
        "choice" => "onbellekleme",
        "probabilities" => { "onbellekleme" => 0.8, "paralellestirme" => 0.15, "diger" => 0.05 },
        "confidence" => 0.8
      }
    },
    "usage" => { "input_tokens" => 120, "output_tokens" => 0 }
  }.freeze

  def kaydedici(yanit)
    istekler = []
    tasiyici = lambda do |uri, basliklar, govde|
      istekler << { uri:, basliklar:, govde: JSON.parse(govde) }
      yanit.respond_to?(:call) ? yanit.call : yanit
    end
    [tasiyici, istekler]
  end

  def gemini(tasiyici)
    Istemciler::GeminiIstemcisi.new(api_anahtari: "test-anahtar", model: "gemini-decision-1",
                                    url: Istemciler::GeminiIstemcisi::VARSAYILAN_URL, tasiyici:)
  end

  def jev(tasiyici)
    Istemciler::JevIstemcisi.new(api_anahtari: "test-anahtar", model: "typesafe/jev-1.14",
                                 url: Istemciler::JevIstemcisi::VARSAYILAN_URL, tasiyici:)
  end

  def karar(istemci)
    istemci.karar_ver(durum_metni: "Uygulamam yavaş", talimat: "Hangi çözüm?", secenekler: SECENEKLER)
  end

  def test_gemini_istegi_input_ve_api_anahtari_basligi_kullanir
    tasiyici, istekler = kaydedici(Yanit.new(kod: "200", govde: JSON.generate(BASARILI_YANIT)))
    karar(gemini(tasiyici))

    istek = istekler.fetch(0)
    assert_equal "/v1beta/decisions", istek[:uri].path
    assert_equal "test-anahtar", istek[:basliklar].fetch("x-goog-api-key")
    assert_equal "Uygulamam yavaş", istek[:govde].fetch("input")
    refute istek[:govde].key?("state")

    soru = istek[:govde].dig("questions", "secim")
    assert_equal "choice", soru.fetch("type")
    assert_equal %w[onbellekleme paralellestirme diger], soru.fetch("criteria").keys
  end

  def test_jev_istegi_state_ve_bearer_kullanir
    tasiyici, istekler = kaydedici(Yanit.new(kod: "200", govde: JSON.generate(BASARILI_YANIT)))
    karar(jev(tasiyici))

    istek = istekler.fetch(0)
    assert_equal "/api/alpha/decisions", istek[:uri].path
    assert_equal "Bearer test-anahtar", istek[:basliklar].fetch("Authorization")
    assert_equal "typesafe/jev-1.14", istek[:govde].fetch("model")
    assert_equal "Uygulamam yavaş", istek[:govde].fetch("state")
  end

  def test_basarili_yanit_sembol_anahtarli_sonuca_cozulur
    tasiyici, = kaydedici(Yanit.new(kod: "200", govde: JSON.generate(BASARILI_YANIT)))
    sonuc = karar(jev(tasiyici))

    assert_equal :tamam, sonuc.durum
    assert_equal :onbellekleme, sonuc.secim
    assert_in_delta 0.15, sonuc.olasilik(:paralellestirme)
    assert_equal %i[onbellekleme paralellestirme diger], sonuc.siralama.map(&:first)
    assert_kind_of Integer, sonuc.sure_ms
  end

  def test_reddetme_olumsuz_karar_degil_yanitsiz_sayilir
    govde = { "answers" => { "secim" => { "type" => "refusal" } } }
    tasiyici, = kaydedici(Yanit.new(kod: "200", govde: JSON.generate(govde)))
    sonuc = karar(gemini(tasiyici))

    assert_equal :yanitsiz, sonuc.durum
    assert_match(/refusal/, sonuc.mesaj)
  end

  def test_eksik_answers_yanitsiz
    tasiyici, = kaydedici(Yanit.new(kod: "200", govde: "{}"))

    assert_equal :yanitsiz, karar(gemini(tasiyici)).durum
  end

  def test_listede_olmayan_secim_sembole_cevrilmez
    govde = JSON.parse(JSON.generate(BASARILI_YANIT))
    govde["answers"]["secim"]["choice"] = "uydurma_secenek"
    govde["answers"]["secim"]["probabilities"]["uydurma_secenek"] = 0.9
    tasiyici, = kaydedici(Yanit.new(kod: "200", govde: JSON.generate(govde)))
    sonuc = karar(jev(tasiyici))

    assert_equal :yanitsiz, sonuc.durum
    refute_includes Symbol.all_symbols.map(&:to_s), "uydurma_secenek"
  end

  def test_http_hatasi_yanitsiz_ve_mesajli
    tasiyici, = kaydedici(Yanit.new(kod: "401", govde: '{"error":"invalid key"}'))
    sonuc = karar(jev(tasiyici))

    assert_equal :yanitsiz, sonuc.durum
    assert_match(/401/, sonuc.mesaj)
  end

  def test_ag_hatasi_programi_cokertmez
    tasiyici, = kaydedici(-> { raise Net::OpenTimeout })
    sonuc = karar(gemini(tasiyici))

    assert_equal :yanitsiz, sonuc.durum
    assert_match(/OpenTimeout/, sonuc.mesaj)
  end

  def test_bozuk_json_programi_cokertmez
    tasiyici, = kaydedici(Yanit.new(kod: "200", govde: "<html>"))

    assert_equal :yanitsiz, karar(gemini(tasiyici)).durum
  end
end

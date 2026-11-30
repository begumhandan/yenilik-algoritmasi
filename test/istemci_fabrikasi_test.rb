# frozen_string_literal: true

require_relative "test_helper"

class IstemciFabrikasiTest < Minitest::Test
  F = Yenilik::IstemciFabrikasi
  Istemciler = Yenilik::Istemciler

  def test_anahtar_yoksa_fail_closed_hata
    hata = assert_raises(F::AnahtarYok) { F.olustur(env: {}) }

    assert_match(/GEMINI_API_KEY/, hata.message)
    assert_match(/--demo/, hata.message)
  end

  def test_bos_anahtar_tanimsiz_sayilir
    assert_raises(F::AnahtarYok) { F.olustur(env: { "GEMINI_API_KEY" => "   " }) }
  end

  def test_openrouter_anahtari_jev_secer
    istemci = F.olustur(env: { "OPENROUTER_API_KEY" => "x" })

    assert_instance_of Istemciler::JevIstemcisi, istemci
    assert_equal "typesafe/jev-1.14", istemci.model
  end

  def test_gemini_anahtari_gemini_secer
    assert_instance_of Istemciler::GeminiIstemcisi, F.olustur(env: { "GEMINI_API_KEY" => "x" })
  end

  def test_acik_saglayici_secimi_onceliklidir
    env = { "GEMINI_API_KEY" => "x", "OPENROUTER_API_KEY" => "y", "YENILIK_SAGLAYICI" => "gemini" }

    assert_instance_of Istemciler::GeminiIstemcisi, F.olustur(env:)
  end

  def test_secilen_saglayicinin_anahtari_yoksa_hata
    env = { "GEMINI_API_KEY" => "x", "YENILIK_SAGLAYICI" => "jev" }

    assert_raises(F::AnahtarYok) { F.olustur(env:) }
  end

  def test_model_ortam_degiskeniyle_degistirilebilir
    env = { "OPENROUTER_API_KEY" => "x", "JEV_MODEL" => "~typesafe/jev-latest" }

    assert_equal "~typesafe/jev-latest", F.olustur(env:).model
  end

  def test_demo_acikca_istenir
    assert_instance_of Istemciler::DemoIstemcisi, F.olustur(env: {}, demo: true)
  end
end

# frozen_string_literal: true

require_relative "istemciler/gemini_istemcisi"
require_relative "istemciler/jev_istemcisi"
require_relative "istemciler/demo_istemcisi"

module Yenilik
  # Ortam değişkenlerinden doğru karar istemcisini kurar.
  # API anahtarları yalnızca ENV.fetch ile okunur; koda asla gömülmez.
  module IstemciFabrikasi
    class AnahtarYok < StandardError; end

    SAGLAYICILAR = %w[jev gemini].freeze

    module_function

    # Öncelik: YENILIK_SAGLAYICI > OPENROUTER_API_KEY (Jev) > GEMINI_API_KEY.
    def olustur(env: ENV, demo: false)
      return Istemciler::DemoIstemcisi.new if demo

      case saglayici_sec(env)
      when "jev" then jev(env)
      when "gemini" then gemini(env)
      end
    end

    def saglayici_sec(env)
      secilen = env.fetch("YENILIK_SAGLAYICI", "").strip.downcase
      return secilen if SAGLAYICILAR.include?(secilen)
      return "jev" if dolu?(env, "OPENROUTER_API_KEY")
      return "gemini" if dolu?(env, "GEMINI_API_KEY")

      raise AnahtarYok, <<~MESAJ
        Karar modeli için API anahtarı bulunamadı. Şunlardan birini tanımlayın:

          export GEMINI_API_KEY="..."       # ücretsiz: https://aistudio.google.com
          export OPENROUTER_API_KEY="..."   # TypeSafe Jev: https://openrouter.ai

        Anahtarsız arayüzü denemek için: ruby yenilik.rb --demo
        (demo gerçek bir karar modeli değildir.)
      MESAJ
    end

    def jev(env)
      Istemciler::JevIstemcisi.new(
        api_anahtari: anahtar(env, "OPENROUTER_API_KEY"),
        model: env.fetch("JEV_MODEL", Istemciler::JevIstemcisi::VARSAYILAN_MODEL),
        url: env.fetch("OPENROUTER_DECISIONS_URL", Istemciler::JevIstemcisi::VARSAYILAN_URL)
      )
    end

    def gemini(env)
      Istemciler::GeminiIstemcisi.new(
        api_anahtari: anahtar(env, "GEMINI_API_KEY"),
        model: env.fetch("GEMINI_DECISION_MODEL", Istemciler::GeminiIstemcisi::VARSAYILAN_MODEL),
        url: env.fetch("GEMINI_DECISIONS_URL", Istemciler::GeminiIstemcisi::VARSAYILAN_URL)
      )
    end

    def anahtar(env, ad)
      deger = env.fetch(ad) { raise AnahtarYok, "#{ad} tanımlı değil (YENILIK_SAGLAYICI ile bu sağlayıcı seçildi)." }
      raise AnahtarYok, "#{ad} boş." if deger.strip.empty?

      deger.strip
    end

    def dolu?(env, ad) = !env.fetch(ad, "").strip.empty?
  end
end

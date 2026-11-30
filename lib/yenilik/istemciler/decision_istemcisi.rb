# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require_relative "../karar_sonucu"

module Yenilik
  module Istemciler
    # System 1 karar modelleri için ortak Net::HTTP istemcisi.
    #
    # Gemini Decisions API ve OpenRouter Decisions API (Jev) aynı yanıt
    # sözleşmesini kullanır: answers.<soru>.{type, choice, probabilities, confidence}.
    # Alt sınıflar yalnızca uç noktayı, başlıkları ve istek gövdesini belirler.
    class DecisionIstemcisi
      SORU_ANAHTARI = "secim"
      AG_HATALARI = [
        Net::OpenTimeout, Net::ReadTimeout, SocketError, IOError, EOFError,
        Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH,
        OpenSSL::SSL::SSLError, JSON::ParserError
      ].freeze

      # HTTP katmanından bağımsız, sade yanıt (testlerde sahte taşıyıcı döndürür).
      Yanit = Data.define(:kod, :govde) do
        def basarili? = kod.to_i.between?(200, 299)
      end

      attr_reader :model

      # tasiyici: ->(uri, basliklar, json_metni) { Yanit } — verilmezse gerçek Net::HTTP.
      def initialize(api_anahtari:, model:, url:, zaman_asimi: 15, tasiyici: nil)
        @api_anahtari = api_anahtari
        @model = model
        @uri = URI(url)
        @zaman_asimi = zaman_asimi
        @tasiyici = tasiyici || method(:net_http_gonder)
      end

      def saglayici_adi
        raise NotImplementedError
      end

      # durum_metni: modelin değerlendireceği bağlam (kullanıcının niyeti vb.)
      # talimat:     soru cümlesi
      # secenekler:  Katalog::Secenek dizisi ("diğer" dahil)
      def karar_ver(durum_metni:, talimat:, secenekler:)
        govde = istek_govdesi(durum_metni:, sorular: { SORU_ANAHTARI => soru(talimat, secenekler) })
        baslangic = simdi_ms
        yanit = gonder(govde)
        sure_ms = (simdi_ms - baslangic).round

        return http_hatasi(yanit, sure_ms) unless yanit.basarili?

        cozumle(JSON.parse(yanit.govde), secenekler, sure_ms)
      rescue *AG_HATALARI => hata
        KararSonucu.yanitsiz(saglayici: saglayici_adi, mesaj: "Bağlantı hatası: #{hata.class}")
      end

      private

      def soru(talimat, secenekler)
        {
          "type" => "choice",
          "instructions" => talimat,
          "criteria" => secenekler.to_h { |secenek| [secenek.anahtar.to_s, "#{secenek.ad}: #{secenek.aciklama}"] }
        }
      end

      def istek_govdesi(durum_metni:, sorular:)
        raise NotImplementedError
      end

      def basliklar
        raise NotImplementedError
      end

      def gonder(govde)
        @tasiyici.call(@uri, basliklar.merge("Content-Type" => "application/json"), JSON.generate(govde))
      end

      def net_http_gonder(uri, istek_basliklari, json_metni)
        istek = Net::HTTP::Post.new(uri)
        istek_basliklari.each { |ad, deger| istek[ad] = deger }
        istek.body = json_metni

        yanit = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                    open_timeout: @zaman_asimi, read_timeout: @zaman_asimi) do |http|
          http.request(istek)
        end
        Yanit.new(kod: yanit.code, govde: yanit.body)
      end

      # Yanıtı yalnızca bilinen seçenek anahtarlarına eşler; bilinmeyen
      # String'leri asla Symbol'e çevirmez.
      def cozumle(json, secenekler, sure_ms)
        cevap = json.dig("answers", SORU_ANAHTARI)
        unless cevap.is_a?(Hash) && cevap["type"] == "choice"
          tur = cevap.is_a?(Hash) ? cevap["type"] : "eksik"
          return KararSonucu.yanitsiz(saglayici: saglayici_adi, sure_ms:,
                                      mesaj: "Model bu soruyu yanıtlamadı (#{tur}).")
        end

        tablo = secenekler.to_h { |secenek| [secenek.anahtar.to_s, secenek.anahtar] }
        olasiliklar = cevap.fetch("probabilities", {}).filter_map do |anahtar, olasilik|
          sembol = tablo[anahtar]
          [sembol, olasilik.to_f] if sembol
        end.to_h

        secim = tablo[cevap["choice"]]
        if secim.nil? || olasiliklar.empty?
          return KararSonucu.yanitsiz(saglayici: saglayici_adi, sure_ms:,
                                      mesaj: "Model listede olmayan bir seçenek döndürdü.")
        end

        KararSonucu.olustur(secim:, olasiliklar:, guven: cevap.fetch("confidence", olasiliklar.fetch(secim)),
                            sure_ms:, saglayici: saglayici_adi)
      end

      def http_hatasi(yanit, sure_ms)
        KararSonucu.yanitsiz(saglayici: saglayici_adi, sure_ms:,
                             mesaj: "API #{yanit.kod} döndürdü: #{yanit.govde.to_s[0, 160]}")
      end

      def simdi_ms = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
    end
  end
end

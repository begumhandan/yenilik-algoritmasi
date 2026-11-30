# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module Yenilik
  # Aynı soruyu bir generative LLM'e (System 2) serbest metinle sorup
  # yanıt süresini ölçer. Karnedeki "System 1 vs System 2" hız notu içindir.
  # LLM'in cevabı oyunda kullanılmaz; yalnızca süresi ve uzunluğu ölçülür.
  #
  # Generative modeller yoğunlukta 429/503 dönebilir. Bu durumda aynı model bir
  # kez daha denenir, sonra listedeki sıradaki modele geçilir. Ölçülen süre
  # yalnızca BAŞARILI çağrının süresidir (bekleme ve başarısız denemeler sayılmaz).
  class LlmOlcer
    Olcum = Data.define(:saglayici, :sure_ms, :karakter, :hata)
    Yanit = Data.define(:kod, :govde)

    GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/models/%<model>s:generateContent"
    OPENROUTER_URL = "https://openrouter.ai/api/v1/chat/completions"
    GECICI_HATALAR = %w[429 500 502 503 504].freeze
    DENEME_SAYISI = 2
    BEKLEME_SN = 1.5

    def self.olustur(env: ENV)
      if !env.fetch("GEMINI_API_KEY", "").strip.empty?
        new(tur: :gemini, api_anahtari: env.fetch("GEMINI_API_KEY").strip,
            modeller: liste(env.fetch("GEMINI_LLM_MODEL", "gemini-flash-latest,gemini-flash-lite-latest")))
      elsif !env.fetch("OPENROUTER_API_KEY", "").strip.empty?
        new(tur: :openrouter, api_anahtari: env.fetch("OPENROUTER_API_KEY").strip,
            modeller: liste(env.fetch("OPENROUTER_LLM_MODEL", "openrouter/auto")))
      end
    end

    def self.liste(metin) = metin.split(",").map(&:strip).reject(&:empty?)

    # tasiyici: ->(uri, basliklar, json_metni) { Yanit } — testlerde sahtesi verilir.
    # uyuyucu:  ->(saniye) {} — testlerde beklemeyi atlamak için.
    def initialize(tur:, api_anahtari:, modeller:, zaman_asimi: 30, tasiyici: nil, uyuyucu: nil)
      @tur = tur
      @api_anahtari = api_anahtari
      @modeller = modeller
      @zaman_asimi = zaman_asimi
      @tasiyici = tasiyici || method(:net_http_gonder)
      @uyuyucu = uyuyucu || ->(saniye) { sleep(saniye) }
    end

    def saglayici(model = @modeller.first) = "#{@tur == :gemini ? 'Gemini' : 'OpenRouter'} LLM (#{model})"

    def olc(soru)
      son_hata = nil

      @modeller.each do |model|
        DENEME_SAYISI.times do |deneme|
          @uyuyucu.call(BEKLEME_SN) if deneme.positive?
          sonuc = tek_deneme(model, soru)
          return sonuc if sonuc.hata.nil?

          son_hata = sonuc.hata
          break unless GECICI_HATALAR.include?(son_hata.delete_prefix("HTTP "))
        end
      end

      Olcum.new(saglayici: saglayici, sure_ms: nil, karakter: 0,
                hata: "#{son_hata}; #{@modeller.size} model denendi")
    end

    private

    def tek_deneme(model, soru)
      baslangic = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
      yanit = gonder(model, soru)
      sure_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) - baslangic).round

      unless yanit.kod.to_i.between?(200, 299)
        return Olcum.new(saglayici: saglayici(model), sure_ms:, karakter: 0, hata: "HTTP #{yanit.kod}")
      end

      Olcum.new(saglayici: saglayici(model), sure_ms:, karakter: metin(JSON.parse(yanit.govde)).length, hata: nil)
    rescue StandardError => hata
      Olcum.new(saglayici: saglayici(model), sure_ms: nil, karakter: 0, hata: hata.class.to_s)
    end

    def gonder(model, soru)
      uri, govde, basliklar =
        if @tur == :gemini
          [URI(format(GEMINI_URL, model:)),
           { "contents" => [{ "parts" => [{ "text" => soru }] }] },
           { "x-goog-api-key" => @api_anahtari }]
        else
          [URI(OPENROUTER_URL),
           { "model" => model, "messages" => [{ "role" => "user", "content" => soru }] },
           { "Authorization" => "Bearer #{@api_anahtari}" }]
        end
      @tasiyici.call(uri, basliklar.merge("Content-Type" => "application/json"), JSON.generate(govde))
    end

    def net_http_gonder(uri, basliklar, json_metni)
      istek = Net::HTTP::Post.new(uri)
      basliklar.each { |ad, deger| istek[ad] = deger }
      istek.body = json_metni
      yanit = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                                                  open_timeout: @zaman_asimi, read_timeout: @zaman_asimi) do |http|
        http.request(istek)
      end
      Yanit.new(kod: yanit.code, govde: yanit.body)
    end

    def metin(json)
      if @tur == :gemini
        json.dig("candidates", 0, "content", "parts")&.filter_map { |parca| parca["text"] }&.join.to_s
      else
        json.dig("choices", 0, "message", "content").to_s
      end
    end
  end
end

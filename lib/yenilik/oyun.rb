# frozen_string_literal: true

require_relative "ekran"
require_relative "tur"
require_relative "karne"
require_relative "istemci_fabrikasi"
require_relative "llm_olcer"

module Yenilik
  # Komut satırı girişi: argümanları okur, turları oynatır, karneleri basar.
  class Oyun
    KULLANIM = <<~METIN
      Kullanım: ruby yenilik.rb [seçenekler]

        --demo      API anahtarı olmadan çevrimdışı demo (gerçek karar modeli DEĞİL)
        --llm-yok   Generative LLM hız ölçümünü atla
        -h, --help  Bu yardımı göster

      Ortam değişkenleri:
        GEMINI_API_KEY        Gemini Decision 1 (ücretsiz katman)
        OPENROUTER_API_KEY    TypeSafe Jev (OpenRouter Decisions API)
        YENILIK_SAGLAYICI     jev | gemini (ikisi de tanımlıysa seçim)
    METIN

    # Derste (30 Kasım 2026) canlı ölçülen referans değerler.
    DERS_REFERANSI = "Derste canlı ölçüm: Claude (generative) ~10–11 sn, Jev (refleks) ~250 ms."

    def initialize(argv: ARGV, env: ENV, giris: $stdin, cikis: $stdout, rastgele: Random.new)
      @argv = argv
      @env = env
      @giris = giris
      @ekran = Ekran.new(cikis:, env:)
      @rastgele = rastgele
    end

    def calistir
      if (@argv & %w[-h --help]).any?
        @ekran.yaz(KULLANIM)
        return 0
      end

      istemci = IstemciFabrikasi.olustur(env: @env, demo: @argv.include?("--demo"))
      llm_olcer = @argv.include?("--llm-yok") || @argv.include?("--demo") ? nil : LlmOlcer.olustur(env: @env)
      karsilama(istemci)

      sonuclar = []
      loop do
        sonuc = Tur.new(istemci:, ekran: @ekran, giris: @giris, llm_olcer:, rastgele: @rastgele).oyna
        sonuclar << sonuc
        karne_bas(sonuc, sonuclar.size)
        break unless devam_mi?
      end
      ozet_bas(sonuclar) if sonuclar.size > 1
      0
    rescue IstemciFabrikasi::AnahtarYok => hata
      @ekran.hata("Fail-closed: karar modeli olmadan oyun başlamaz.")
      @ekran.yaz(hata.message)
      1
    rescue Tur::Iptal
      @ekran.yaz
      @ekran.bilgi("Girdi sona erdi, çıkılıyor.")
      ozet_bas(sonuclar) if sonuclar && sonuclar.size > 1
      0
    rescue Interrupt
      @ekran.yaz
      @ekran.bilgi("Görüşmek üzere.")
      130
    end

    private

    def karsilama(istemci)
      @ekran.yaz(@ekran.renk("Yazılım Mühendisliği için Yenilik Algoritması", :kalin, :mor))
      @ekran.bilgi("Hız (System 1 karar modeli) + Altshuller TRIZ çelişki matrisi")
      @ekran.yaz("Karar modeli: #{@ekran.renk(istemci.saglayici_adi, :yesil)}")
      @ekran.uyari("DEMO modu: puanlar gerçek bir karar modeline dayanmıyor.") if istemci.is_a?(Istemciler::DemoIstemcisi)
    end

    def karne_bas(sonuc, tur_no)
      karne = sonuc.karne
      @ekran.baslik("Adım 4 — Karne (Tur #{tur_no})")
      @ekran.bilgi("Niyet: #{sonuc.niyet}")

      @ekran.tablo(
        ["Adım", "Sen", "Model", "2. güçlü", "Süre", "Ceza"],
        karne.satirlar.map { |satir| tablo_satiri(satir) }
      )

      karne.satirlar.select(&:puanlandi).each do |satir|
        @ekran.yaz("#{@ekran.renk(satir.ad, :kalin)}: #{satir.not_metni}")
      end
      karne.uyarilar.each { |uyari| @ekran.uyari(uyari) }

      hiz_notu(karne, sonuc.llm_olcumu)

      renk = karne.toplam_ceza.zero? ? :yesil : :sari
      @ekran.yaz
      @ekran.yaz("Toplam ceza: #{@ekran.renk(karne.toplam_ceza, :kalin, renk)}  ·  " \
                 "Seviye: #{@ekran.renk(karne.seviye, :kalin, :mor)}  " \
                 "(#{karne.puanlanan_adim_sayisi}/#{karne.satirlar.size} adım puanlandı)")
      karne.rozetler.each { |rozet| @ekran.yaz(@ekran.renk("🏅 #{rozet}", :yesil)) }
    end

    def tablo_satiri(satir)
      model = satir.model
      model_hucresi, ikinci_hucresi =
        if model.yanitli?
          ikinci = model.ikinci_guclu
          ["%#{Karne.yuzde(model.guven)} #{Karne.ad(model.secim)}",
           ikinci ? "%#{Karne.yuzde(ikinci.last)} #{Karne.ad(ikinci.first)}" : "-"]
        else
          [@ekran.renk("yanıt yok", :kirmizi), "-"]
        end

      ceza = if !satir.puanlandi then @ekran.renk("puanlanmadı", :sari)
             elsif satir.ceza.zero? then @ekran.renk("0 ✓", :yesil)
             else @ekran.renk(satir.ceza, :kirmizi)
             end

      [satir.ad, Karne.ad(satir.kullanici), model_hucresi, ikinci_hucresi,
       model.sure_ms ? "#{model.sure_ms} ms" : "-", ceza]
    end

    def hiz_notu(karne, llm)
      ortalama = karne.ortalama_model_ms
      @ekran.yaz
      @ekran.yaz(@ekran.renk("Hız notu (System 1 vs System 2)", :kalin))
      @ekran.yaz("  Karar modeli: ortalama #{ortalama || '-'} ms / karar, metin üretmeden.")

      if llm.nil?
        @ekran.bilgi("  Generative LLM ölçümü yapılmadı. #{DERS_REFERANSI}")
      elsif llm.hata
        @ekran.bilgi("  #{llm.saglayici} ölçülemedi (#{llm.hata}). #{DERS_REFERANSI}")
      else
        kat = ortalama&.positive? ? (llm.sure_ms.to_f / ortalama).round(1) : nil
        @ekran.yaz("  #{llm.saglayici}: #{llm.sure_ms} ms, #{llm.karakter} karakter metin üretti (aynı soru).")
        @ekran.yaz("  → Karar modeli bu turda #{@ekran.renk("~#{kat}x", :kalin, :yesil)} daha hızlı.") if kat
      end
    end

    def devam_mi?
      @ekran.yaz
      @ekran.cikis.print(@ekran.renk("Yeni tur oynamak ister misin? (e/h) › ", :mavi))
      cevap = @giris.gets
      !cevap.nil? && cevap.strip.downcase(:turkic).start_with?("e")
    end

    def ozet_bas(sonuclar)
      @ekran.baslik("Tüm turların özeti")
      @ekran.tablo(
        ["Tur", "Niyet", "Ceza", "Seviye", "Ort. model süresi"],
        sonuclar.each_with_index.map do |sonuc, i|
          niyet = sonuc.niyet.length > 40 ? "#{sonuc.niyet[0, 39]}…" : sonuc.niyet
          ms = sonuc.karne.ortalama_model_ms
          [(i + 1).to_s, niyet, sonuc.karne.toplam_ceza.to_s, sonuc.karne.seviye, ms ? "#{ms} ms" : "-"]
        end
      )
      toplam = sonuclar.sum { |sonuc| sonuc.karne.toplam_ceza }
      @ekran.yaz("Genel toplam ceza: #{toplam}  ·  Genel seviye: #{Karne.seviye((toplam.to_f / sonuclar.size).round)} (tur başına ortalama)")
    end
  end
end

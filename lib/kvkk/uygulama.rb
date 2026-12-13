# frozen_string_literal: true

require "securerandom"
require "fileutils"
require_relative "../yenilik/ekran"
require_relative "../yenilik/istemci_fabrikasi"
require_relative "veri"
require_relative "sentetik"
require_relative "bicim"
require_relative "karar"
require_relative "olcum"
require_relative "karne"

module Kvkk
  # ruby kvkk.rb — Vaka 21: Kişiselleştirme ↔ KVKK (veri minimizasyonu)
  class Uygulama
    KULLANIM = <<~METIN
      Kullanım: ruby kvkk.rb [seçenekler]

        --otomatik   Kullanıcı tahminini atla (yalnızca model kararları + ölçüm)
        --kosu N     Ölçüm koşusu sayısı (varsayılan 5, en az 5 önerilir)
        --adet N     Koşu başına sentetik müşteri sayısı (varsayılan 3000)
        --demo       API anahtarı olmadan çevrimdışı demo (gerçek karar modeli DEĞİL)
        -h, --help   Bu yardım

      Ortam değişkenleri:
        GEMINI_API_KEY / OPENROUTER_API_KEY   karar modeli (Gemini Decision / TypeSafe Jev)
        KVKK_TAKMA_AD_ANAHTARI                takma ad (HMAC) anahtarı; yoksa her çalıştırmada rastgele üretilir
    METIN

    KISAYOLLAR = { "g" => :gerekli, "m" => :maskele, "s" => :sil, "h" => :hicbiri }.freeze
    SONUC_DOSYASI = File.join("sonuclar", "olcum.md")

    def initialize(argv: ARGV, env: ENV, giris: $stdin, cikis: $stdout)
      @argv = argv
      @env = env
      @giris = giris
      @ekran = Yenilik::Ekran.new(cikis:, env:)
    end

    def calistir
      return yardim if (@argv & %w[-h --help]).any?

      istemci = Yenilik::IstemciFabrikasi.olustur(env: @env, demo: @argv.include?("--demo"))
      kosu_sayisi = sayi_secenegi("--kosu", 5)
      adet = sayi_secenegi("--adet", 3000)
      anahtar = @env.fetch("KVKK_TAKMA_AD_ANAHTARI") { SecureRandom.hex(16) }

      vaka_karti(istemci)
      evren = Sentetik.uret(adet:, tohum: 1)
      alanlar = Sentetik::SUTUNLAR
      ornek_goster(evren)

      # Karar noktası: model her alan için paralel düşünürken kullanıcı kendi tahminini girer.
      isler = Karar.baslat(istemci, evren.satirlar, alanlar)
      kullanici = @argv.include?("--otomatik") ? nil : kullanici_kararlari(evren, alanlar)
      sonuclar = isler.transform_values(&:value)

      karne_satirlari = kararlari_goster(alanlar, sonuclar, kullanici)
      politikalar = politikalar_kur(alanlar, sonuclar, kullanici)

      @ekran.baslik("Ölçüm — #{kosu_sayisi} koşu × #{adet} sentetik müşteri")
      @ekran.bilgi("(Her koşu farklı tohumla yeni bir evren üretir; tüm politikalar aynı evrenlerde ölçülür.)")
      ozetler = Olcum.kos(politikalar, kosu_sayisi:, adet:, takma_ad_anahtari: anahtar)
      olcum_goster(ozetler)

      karne_goster(karne_satirlari, ozetler, kullanici)
      rapor_yaz(alanlar, sonuclar, ozetler, istemci, kosu_sayisi, adet)
      0
    rescue Yenilik::IstemciFabrikasi::AnahtarYok => hata
      @ekran.hata("Fail-closed: karar modeli olmadan program çalışmaz.")
      @ekran.yaz(hata.message)
      1
    rescue Interrupt
      @ekran.yaz
      @ekran.bilgi("Görüşmek üzere.")
      130
    end

    private

    def yardim
      @ekran.yaz(KULLANIM)
      0
    end

    def sayi_secenegi(ad, varsayilan)
      indeks = @argv.index(ad)
      return varsayilan unless indeks

      deger = Integer(@argv.fetch(indeks + 1, ""), 10, exception: false)
      deger&.positive? ? deger : varsayilan
    end

    def vaka_karti(istemci)
      @ekran.yaz(@ekran.renk("Vaka 21 — Kişiselleştirme ↔ KVKK (veri minimizasyonu)", :kalin, :mor))
      @ekran.yaz("Bir e-ticaret sitesi müşteri CRM'inden kategori önerisi yapmak istiyor.")
      @ekran.yaz("  ↑ İyileşen: öneri isabeti (%)   ↓ Bozulan: yeniden tanınma oranı (%), ham kişisel alan (adet)")
      @ekran.yaz("  TRIZ: #2 Çıkarma + #24 Aracı (maskeleme katmanı) + koşulda ayırma (yalnızca k<5 gruplar)")
      @ekran.yaz("Karar modeli: #{@ekran.renk(istemci.saglayici_adi, :yesil)}")
      return unless istemci.is_a?(Yenilik::Istemciler::DemoIstemcisi)

      @ekran.uyari("DEMO modu: kararlar gerçek bir karar modelinden gelmiyor.")
    end

    def ornek_goster(evren)
      @ekran.baslik("Sentetik müşteri verisi (gerçek kişi yok)")
      gosterilen = %w[ad_soyad tc_kimlik_no e_posta dogum_tarihi ilce satin_alma_gecmisi]
      @ekran.tablo(gosterilen, evren.satirlar.first(3).map { |s| s.values_at(*gosterilen) })
      @ekran.bilgi("Karar modeline DEĞER gönderilmez; yalnızca alan adı + biçim + amaç gider.")
    end

    def kullanici_kararlari(evren, alanlar)
      @ekran.baslik("Senin kararın (model bu sırada paralel düşünüyor)")
      @ekran.yaz("Her alan için: [g]erekli · [m]askele · [s]il · [h]içbiri")
      alanlar.to_h do |alan|
        bicim = Bicim.tarif(evren.satirlar.map { |s| s.fetch(alan) })
        [alan, kisayol_sor("#{alan.ljust(19)} #{@ekran.renk("(#{bicim})", :soluk)}")]
      end
    end

    def kisayol_sor(istem)
      loop do
        @ekran.cikis.print("  #{istem} › ")
        satir = @giris.gets
        raise Interrupt if satir.nil?

        secim = KISAYOLLAR[satir.strip.downcase]
        return secim if secim

        @ekran.uyari("g, m, s veya h gir.")
      end
    end

    def kararlari_goster(alanlar, sonuclar, kullanici)
      @ekran.baslik("Karar noktası — model × sen")
      satirlar = alanlar.map do |alan|
        Karne.satir(alan, kullanici&.fetch(alan), sonuclar.fetch(alan))
      end

      @ekran.tablo(
        ["Alan", "Model kararı", "2. güçlü", "Süre", "Uygulanan", "Sen", "Ceza"],
        satirlar.map { |satir| karar_satiri(satir, kullanici) }
      )

      sureler = sonuclar.values.filter_map(&:sure_ms)
      unless sureler.empty?
        @ekran.yaz("Karar süresi: ortalama #{@ekran.renk("#{(sureler.sum.fdiv(sureler.size)).round} ms", :kalin, :yesil)} " \
                   "(en hızlı #{sureler.min} ms, en yavaş #{sureler.max} ms, #{sureler.size} paralel karar)")
      end

      sonuclar.each do |alan, sonuc|
        next unless Karar.politika(sonuc) == :karar_yok

        neden = sonuc.yanitli? ? "\"Hiçbiri\" dedi" : "yanıt vermedi (#{sonuc.mesaj})"
        @ekran.uyari("#{alan}: model #{neden} → karar UYDURULMADI; alan yayımlanmadı, insan onayı bekliyor.")
      end
      satirlar
    end

    def karar_satiri(satir, kullanici)
      model = satir.model
      ikinci = model.ikinci_guclu
      model_hucresi = model.yanitli? ? "%#{yuzde(model.guven)} #{ad(model.secim)}" : @ekran.renk("yanıt yok", :kirmizi)
      uygulanan = Karar.politika(model)
      uygulanan_hucresi = uygulanan == :karar_yok ? @ekran.renk("karar yok", :sari) : ad(uygulanan)
      ceza = if kullanici.nil? then "-"
             elsif !satir.puanlandi then @ekran.renk("puanlanmadı", :sari)
             elsif satir.ceza.zero? then @ekran.renk("0 ✓", :yesil)
             else @ekran.renk(satir.ceza, :kirmizi)
             end

      [satir.alan, model_hucresi, ikinci ? "%#{yuzde(ikinci.last)} #{ad(ikinci.first)}" : "-",
       model.sure_ms ? "#{model.sure_ms} ms" : "-", uygulanan_hucresi,
       satir.kullanici ? ad(satir.kullanici) : "-", ceza]
    end

    def politikalar_kur(alanlar, sonuclar, kullanici)
      liste = [
        Olcum.ham_politika(alanlar),
        Olcum.naif_politika(alanlar),
        Olcum::Politika.new(ad: "Sonra: model + TRIZ", kararlar: sonuclar.transform_values { |s| Karar.politika(s) },
                            kosulda_ayirma: true)
      ]
      return liste unless kullanici

      liste << Olcum::Politika.new(ad: "Senin politikan + TRIZ",
                                   kararlar: kullanici.transform_values { |k| k == :hicbiri ? :karar_yok : k },
                                   kosulda_ayirma: true)
    end

    def olcum_goster(ozetler)
      @ekran.tablo(
        ["Politika", "↑ Öneri isabeti %", "↓ Yeniden tanınma %", "Ham kişisel alan", "Gizlenen satır", "Maskeleme ms"],
        ozetler.map do |ozet|
          [ozet.politika.ad, ort_ss(ozet, :isabet), ort_ss(ozet, :yeniden_tanima),
           format("%.0f", ozet.ortalama(:ham_kisisel_alan)), format("%.0f", ozet.ortalama(:bastirilan_satir)),
           format("%.0f", ozet.ortalama(:sure_ms))]
        end
      )
      ham, = ozetler
      model = ozetler.detect { |o| o.politika.ad.start_with?("Sonra") }
      fark = model.ortalama(:isabet) - ham.ortalama(:isabet)
      @ekran.yaz("Model + TRIZ, ham veriye göre: isabet #{format('%+.1f', fark)} puan, " \
                 "yeniden tanınma %#{format('%.1f', ham.ortalama(:yeniden_tanima))} → " \
                 "%#{format('%.1f', model.ortalama(:yeniden_tanima))}")
    end

    def karne_goster(satirlar, ozetler, kullanici)
      return unless kullanici

      kullanici_ozeti = ozetler.detect { |o| o.politika.ad.start_with?("Senin") }
      model_ozeti = ozetler.detect { |o| o.politika.ad.start_with?("Sonra") }
      ceza = Karne.toplam_ceza(satirlar, kullanici_ozeti)

      @ekran.baslik("Karne")
      @ekran.yaz("Senin politikan: isabet %#{format('%.1f', kullanici_ozeti.ortalama(:isabet))}, " \
                 "yeniden tanınma %#{format('%.1f', kullanici_ozeti.ortalama(:yeniden_tanima))}  ·  " \
                 "Modelinki: isabet %#{format('%.1f', model_ozeti.ortalama(:isabet))}, " \
                 "yeniden tanınma %#{format('%.1f', model_ozeti.ortalama(:yeniden_tanima))}")
      @ekran.yaz("Toplam ceza: #{@ekran.renk(ceza, :kalin)}  ·  Seviye: #{@ekran.renk(Karne.seviye(ceza), :kalin, :mor)}")
      Karne.rozetler(satirlar, kullanici_ozeti, model_ozeti).each { |rozet| @ekran.yaz(@ekran.renk("🏅 #{rozet}", :yesil)) }
    end

    def rapor_yaz(alanlar, sonuclar, ozetler, istemci, kosu_sayisi, adet)
      FileUtils.mkdir_p(File.dirname(SONUC_DOSYASI))
      File.write(SONUC_DOSYASI, rapor(alanlar, sonuclar, ozetler, istemci, kosu_sayisi, adet))
      @ekran.bilgi("Ölçüm raporu yazıldı: #{SONUC_DOSYASI}")
    end

    def rapor(alanlar, sonuclar, ozetler, istemci, kosu_sayisi, adet)
      kararlar = alanlar.map do |alan|
        s = sonuclar.fetch(alan)
        dagilim = s.siralama.map { |k, p| "#{ad(k)} %#{yuzde(p)}" }.join(", ")
        "| `#{alan}` | #{ad(Karar.politika(s))} | #{dagilim.empty? ? s.mesaj : dagilim} | #{s.sure_ms || '-'} |"
      end
      ozet_satirlari = ozetler.map do |o|
        "| #{o.politika.ad} | #{ort_ss(o, :isabet)} | #{ort_ss(o, :yeniden_tanima)} | " \
          "#{format('%.0f', o.ortalama(:ham_kisisel_alan))} | #{format('%.0f', o.ortalama(:bastirilan_satir))} |"
      end
      kosu_satirlari = ozetler.flat_map do |o|
        o.kosular.map do |k|
          "| #{o.politika.ad} | #{k.tohum} | #{format('%.1f', k.isabet)} | #{format('%.1f', k.yeniden_tanima)} | #{k.bastirilan_satir} |"
        end
      end
      sureler = sonuclar.values.filter_map(&:sure_ms)

      <<~MD
        <!-- ruby kvkk.rb ile üretildi: #{Time.now.strftime('%Y-%m-%d %H:%M')} · #{istemci.saglayici_adi} · #{kosu_sayisi} koşu × #{adet} müşteri -->
        ### Ölçüm (#{kosu_sayisi} koşu ort. ± std. sapma, #{adet} sentetik müşteri/koşu)

        | Politika | ↑ Öneri isabeti (%) | ↓ Yeniden tanınma (%) | Ham kişisel alan (adet) | Gizlenen satır (k<5) |
        |---|---|---|---|---|
        #{ozet_satirlari.join("\n")}

        Karar süresi (ms): ortalama #{sureler.empty? ? '-' : (sureler.sum.fdiv(sureler.size)).round}, en hızlı #{sureler.min || '-'}, en yavaş #{sureler.max || '-'} (#{sureler.size} paralel karar, #{istemci.saglayici_adi})

        ### Karar noktası: model kararları

        | Alan | Uygulanan | Model dağılımı | Süre (ms) |
        |---|---|---|---|
        #{kararlar.join("\n")}

        <details><summary>Koşu koşu sonuçlar</summary>

        | Politika | Tohum | İsabet (%) | Yeniden tanınma (%) | Gizlenen satır |
        |---|---|---|---|---|
        #{kosu_satirlari.join("\n")}

        </details>
      MD
    end

    def ort_ss(ozet, alan) = format("%.1f ± %.1f", ozet.ortalama(alan), ozet.sapma(alan))

    def yuzde(olasilik) = (olasilik.to_f * 100).round

    def ad(anahtar)
      case anahtar
      when :karar_yok then "Karar yok (insana sor)"
      when nil then "-"
      else Veri.secenekler.detect { |s| s.anahtar == anahtar }&.ad || anahtar.to_s
      end
    end
  end
end

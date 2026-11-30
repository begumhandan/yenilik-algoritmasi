# frozen_string_literal: true

require_relative "katalog"
require_relative "celiski_matrisi"
require_relative "karne"
require_relative "llm_olcer"

module Yenilik
  # Tek bir oyun turu: Niyet -> Problem -> Çelişki -> TRIZ çözüm -> Karne.
  #
  # Her seçim adımında karar modeli bir Thread içinde, kullanıcı seçim
  # yaparken PARALEL çalışır; kullanıcı modelin cevabını karneye kadar görmez.
  class Tur
    class Iptal < StandardError; end

    Sonuc = Data.define(:niyet, :karne, :llm_olcumu, :yol)

    SENARYOLAR = [
      "Uygulamam çok yavaş, kullanıcılar sayfaların geç açıldığından şikayet ediyor.",
      "AI ile günde 10.000 satır kod üretiyoruz ama kod incelemesi (code review) darboğaz oldu.",
      "Kod tekrarını azaltmak için hazır bir kütüphane ekledik, şimdi her sürüm güncellemesinde kodumuz kırılıyor.",
      "Kullanıcı sayımız bir ayda 10 katına çıktı, sunucularımız yükü kaldıramıyor.",
      "Bulut faturamız her ay artıyor, yönetim maliyeti düşürmemizi istiyor."
    ].freeze

    # Generative LLM ölçümü için karnede en fazla bu kadar beklenir.
    LLM_BEKLEME_SINIRI_SN = 45

    def initialize(istemci:, ekran:, giris: $stdin, llm_olcer: nil, rastgele: Random.new,
                   llm_bekleme_siniri: LLM_BEKLEME_SINIRI_SN)
      @istemci = istemci
      @ekran = ekran
      @giris = giris
      @llm_olcer = llm_olcer
      @rastgele = rastgele
      @llm_bekleme_siniri = llm_bekleme_siniri
    end

    def oyna
      niyet = niyet_al
      adimlar = []

      # Adım 2 — iyileştirilecek problem
      problem_secenekleri = karistir(Katalog::PROBLEMLER)
      adim2 = secim_adimi(
        ad: "Adım 2 (Problem)",
        soru: "Bu durumda en çok hangi problemi iyileştirmek istiyorsun?",
        durum_metni: "Yazılım ekibinin durumu: #{niyet}",
        talimat: "Bu yazılım mühendisliği durumunda iyileştirilmesi gereken ana parametre hangisi?",
        secenekler: problem_secenekleri
      )
      adimlar << adim2
      iyilesen = adim2.kullanici
      if iyilesen == :diger
        @ekran.uyari("Çelişki matrisi 'diğer' için çözüm üretemez. Devam etmek için sana en yakın parametreyi seç.")
        iyilesen = numara_sec(problem_secenekleri)
      end

      # Adım 3a — çelişki (bozulan problem)
      iyilesen_ad = Katalog.problem(iyilesen).ad
      celiski_secenekleri = karistir(Katalog::PROBLEMLER.reject { |p| p.anahtar == iyilesen })
      adim3a = secim_adimi(
        ad: "Adım 3a (Çelişki)",
        soru: "'#{iyilesen_ad}' iyileştirilirken ne bozulur / negatif etkilenir?",
        durum_metni: "Yazılım ekibinin durumu: #{niyet}\nİyileştirilecek parametre: #{iyilesen_ad}",
        talimat: "Bu parametre iyileştirilmeye çalışıldığında en çok hangi parametre olumsuz etkilenir (TRIZ çelişkisi)?",
        secenekler: celiski_secenekleri
      )
      adimlar << adim3a
      kotulesen = adim3a.kullanici

      # Adım 3b — TRIZ çözüm adayı
      hucre = CeliskiMatrisi.hucre(iyilesen, kotulesen)
      kotulesen_ad = Katalog.problem(kotulesen).ad
      cozum_secenekleri = karistir(CeliskiMatrisi.cozum_adaylari(iyilesen, kotulesen))
      if hucre.kaynak == :varsayilan
        @ekran.bilgi("(Bu çelişki için matriste özel hücre yok; '#{iyilesen_ad}' için genel TRIZ ilkeleri öneriliyor.)")
      end
      durum3b = "Yazılım ekibinin durumu: #{niyet}\nİyileştirilecek: #{iyilesen_ad}\nBu sırada bozulan: #{kotulesen_ad}"
      llm_is = llm_olcumunu_baslat(durum3b, cozum_secenekleri)
      adimlar << secim_adimi(
        ad: "Adım 3b (Çözüm)",
        soru: "Bu çelişkiyi (#{iyilesen_ad} ↑ / #{kotulesen_ad} ↓) aşmak için hangi çözüm?",
        durum_metni: durum3b,
        talimat: "Bu TRIZ çelişkisini, bozulan parametreyi kötüleştirmeden aşmak için en uygun çözüm hangisi?",
        secenekler: cozum_secenekleri
      )

      Sonuc.new(niyet:, karne: Karne.degerlendir(adimlar), llm_olcumu: llm_olcumunu_bekle(llm_is),
                yol: { iyilesen:, kotulesen:, hucre: })
    end

    private

    def niyet_al
      @ekran.baslik("Adım 1 — Niyet / Problem")
      @ekran.yaz("Yaşadığın yazılım mühendisliği problemini bir cümleyle yaz.")
      @ekran.bilgi("Hazır senaryo için numara gir:")
      SENARYOLAR.each_with_index { |senaryo, i| @ekran.bilgi("  #{i + 1}) #{senaryo}") }

      loop do
        girdi = satir_oku("Niyetin")
        if girdi.match?(/\A\d+\z/) && (1..SENARYOLAR.size).cover?(girdi.to_i)
          secilen = SENARYOLAR.fetch(girdi.to_i - 1)
          @ekran.yaz(@ekran.renk("→ #{secilen}", :camgobegi))
          return secilen
        end
        return girdi if girdi.length >= 8

        @ekran.uyari("Biraz daha açık yaz (en az birkaç kelime) ya da 1-#{SENARYOLAR.size} arası bir senaryo seç.")
      end
    end

    # Modeli arka planda başlatır, kullanıcının seçimini alır, sonra modeli bekler.
    def secim_adimi(ad:, soru:, durum_metni:, talimat:, secenekler:)
      tum_secenekler = secenekler + [Katalog::DIGER]
      model_isi = Thread.new do
        @istemci.karar_ver(durum_metni:, talimat:, secenekler: tum_secenekler)
      end
      model_isi.report_on_exception = false

      @ekran.baslik(ad)
      @ekran.yaz(soru)
      kullanici = numara_sec(tum_secenekler)

      @ekran.bilgi("(model paralelde düşünüyordu; cevabı karnede…)")
      Karne::Adim.new(ad:, kullanici:, model: model_isi.value, secenekler: tum_secenekler)
    end

    def numara_sec(secenekler)
      secenekler.each_with_index do |secenek, i|
        etiket = secenek.triz ? @ekran.renk(" [TRIZ #{secenek.triz}]", :soluk) : ""
        @ekran.yaz("  #{@ekran.renk((i + 1).to_s.rjust(2), :kalin)}) #{secenek.ad}#{etiket}")
      end

      loop do
        girdi = satir_oku("Seçimin (1-#{secenekler.size})")
        sayi = Integer(girdi, exception: false)
        return secenekler.fetch(sayi - 1).anahtar if sayi&.between?(1, secenekler.size)

        @ekran.uyari("Lütfen 1 ile #{secenekler.size} arasında bir numara gir.")
      end
    end

    def satir_oku(istem)
      @ekran.cikis.print(@ekran.renk("#{istem} › ", :mavi))
      satir = @giris.gets
      raise Iptal, "Girdi sona erdi" if satir.nil?

      satir.strip
    end

    # Jev'in ilk seçeneği kayırma eğilimine karşı sıralama her turda karıştırılır.
    def karistir(liste) = liste.shuffle(random: @rastgele)

    # LLM hâlâ yazıyorsa kullanıcıya söyler; sınırı aşarsa ölçümü keser.
    def llm_olcumunu_bekle(is_parcacigi)
      return nil unless is_parcacigi

      if is_parcacigi.alive?
        @ekran.bilgi("(Generative LLM hâlâ metin üretiyor; hız kıyası için en fazla #{@llm_bekleme_siniri} sn bekleniyor…)")
      end
      return is_parcacigi.value if is_parcacigi.join(@llm_bekleme_siniri)

      is_parcacigi.kill
      LlmOlcer::Olcum.new(saglayici: @llm_olcer.saglayici, sure_ms: nil, karakter: 0,
                          hata: "#{@llm_bekleme_siniri} sn içinde yanıt gelmedi (> #{@llm_bekleme_siniri * 1000} ms)")
    end

    def llm_olcumunu_baslat(durum_metni, secenekler)
      return nil unless @llm_olcer

      soru = "#{durum_metni}\n\nAşağıdaki çözümlerden hangisi en uygun? Kısaca gerekçelendir.\n" +
             secenekler.map { |s| "- #{s.ad}: #{s.aciklama}" }.join("\n")
      Thread.new { @llm_olcer.olc(soru) }.tap { |is| is.report_on_exception = false }
    end
  end
end

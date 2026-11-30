# frozen_string_literal: true

module Yenilik
  # Terminal çıktısı: ANSI renkler ve kutu çizgili tablolar (gem kullanmadan).
  # NO_COLOR tanımlıysa veya çıktı bir terminal değilse renk kapatılır.
  class Ekran
    RENKLER = {
      kalin: 1, soluk: 2, kirmizi: 31, yesil: 32, sari: 33, mavi: 34, mor: 35, camgobegi: 36
    }.freeze
    ANSI_DESENI = /\e\[[\d;]*m/

    attr_reader :cikis

    def initialize(cikis: $stdout, renkli: nil, env: ENV)
      @cikis = cikis
      @renkli = renkli.nil? ? (cikis.respond_to?(:tty?) && cikis.tty? && !env.key?("NO_COLOR")) : renkli
    end

    def renk(metin, *stiller)
      return metin.to_s unless @renkli

      kodlar = stiller.map { |stil| RENKLER.fetch(stil) }.join(";")
      "\e[#{kodlar}m#{metin}\e[0m"
    end

    def yaz(metin = "") = cikis.puts(metin)

    def baslik(metin)
      yaz
      yaz(renk("━━ #{metin} #{'━' * [60 - gorunur_uzunluk(metin), 3].max}", :kalin, :camgobegi))
    end

    def uyari(metin) = yaz(renk("⚠  #{metin}", :sari))

    def hata(metin) = yaz(renk("✖  #{metin}", :kirmizi))

    def bilgi(metin) = yaz(renk(metin, :soluk))

    # basliklar: ["Adım", ...], satirlar: [["...", ...], ...]
    def tablo(basliklar, satirlar)
      genislikler = basliklar.each_index.map do |i|
        ([basliklar[i]] + satirlar.map { |satir| satir[i] }).map { |hucre| gorunur_uzunluk(hucre) }.max
      end

      cizgi = ->(sol, orta, sag) { sol + genislikler.map { |g| "─" * (g + 2) }.join(orta) + sag }
      satir_yaz = lambda do |hucreler|
        "│" + hucreler.each_with_index.map { |hucre, i| " #{hizala(hucre, genislikler[i])} " }.join("│") + "│"
      end

      yaz(cizgi.call("┌", "┬", "┐"))
      yaz(satir_yaz.call(basliklar.map { |b| renk(b, :kalin) }))
      yaz(cizgi.call("├", "┼", "┤"))
      satirlar.each { |satir| yaz(satir_yaz.call(satir)) }
      yaz(cizgi.call("└", "┴", "┘"))
    end

    def gorunur_uzunluk(metin) = metin.to_s.gsub(ANSI_DESENI, "").length

    private

    def hizala(metin, genislik)
      metin.to_s + (" " * (genislik - gorunur_uzunluk(metin)))
    end
  end
end

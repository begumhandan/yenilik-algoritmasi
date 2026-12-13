# frozen_string_literal: true

module Kvkk
  # Bir sütunun DEĞERLERİNİ dışarı vermeden biçimini tarif eder.
  # Karar modeline yalnızca bu tarif gider; ham değer asla gönderilmez.
  module Bicim
    KURALLAR = [
      [/\AM\d{6}\z/, "iç müşteri numarası (M + 6 hane)"],
      [/\A\d{11}\z/, "11 haneli sayı"],
      [/\A[^@\s]+@[^@\s]+\z/, "e-posta adresi"],
      [/\A0\d{3} \d{3} \d{2} \d{2}\z/, "telefon numarası"],
      [/\A\d{2}\.\d{2}\.\d{4}\z/, "tarih (GG.AA.YYYY)"],
      [/\A\d{5}\z/, "5 haneli sayı (posta kodu biçimi)"],
      [/\A[^;]+(;[^;]+)+\z/, "noktalı virgülle ayrılmış kategori listesi"],
      [/\A\d+\z/, "tam sayı"]
    ].freeze

    module_function

    # degerler: sütunun örnek değerleri (yalnızca yerelde incelenir)
    def tarif(degerler)
      ornek = degerler.first(50)
      eslesen = KURALLAR.detect { |desen, _| ornek.all? { |deger| desen.match?(deger) } }
      return eslesen.last if eslesen

      farkli = ornek.uniq.size
      farkli <= 3 ? "az sayıda farklı değer alan kısa kod (#{farkli} farklı değer)" : "serbest metin"
    end

    # Modelin göreceği bağlam metni: alan adı + biçim + amaç. Değer yok.
    def model_baglami(alan:, degerler:, amac:)
      <<~METIN
        Alan adı: #{alan}
        Biçim: #{tarif(degerler)}
        Kullanım amacı: #{amac}
      METIN
    end
  end
end

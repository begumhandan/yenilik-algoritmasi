# frozen_string_literal: true

# Rake::TestTask, yükleyici yolunu kabuğa tırnaksız verdiği için
# "C:\Users\Ad Soyad\..." gibi boşluklu yollarda kırılıyor. Bu görev Ruby'yi
# argüman dizisiyle (kabuk olmadan) çağırır; boşluklu yollar güvenlidir.
desc "Minitest birim testlerini çalıştır (ağsız)"
task :test do
  yukleyici = 'Dir[File.join(Dir.pwd, "test", "**", "*_test.rb")].sort.each { |dosya| require dosya }'
  ruby "-w", "-Ilib", "-Itest", "-e", yukleyici
end

task default: :test

#!/usr/bin/env ruby
# frozen_string_literal: true

# Yazılım Mühendisliği için Yenilik Algoritması
# Çalıştırma: ruby yenilik.rb   (yardım: ruby yenilik.rb --help)

require_relative "lib/yenilik"

exit Yenilik::Oyun.new.calistir

#!/usr/bin/env ruby
# frozen_string_literal: true

# Vaka 21 — Kişiselleştirme ↔ KVKK (veri minimizasyonu)
# Çalıştırma: ruby kvkk.rb   (yardım: ruby kvkk.rb --help)

require_relative "lib/kvkk"

exit Kvkk::Uygulama.new.calistir

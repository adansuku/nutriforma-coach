# frozen_string_literal: true

require "zlib"

module Images
  # Tiny PNG encoder over Zlib (NUTRI-057), so the fake provider needs no
  # image gem. Truecolour 8-bit, no alpha: a vertical gradient from `top`
  # to `bottom` (RGB triples).
  module Png
    SIGNATURE = "\x89PNG\r\n\x1A\n".b.freeze

    def self.gradient(width, height, top:, bottom:)
      rows = Array.new(height) do |y|
        ratio = height > 1 ? y.fdiv(height - 1) : 0
        pixel = top.zip(bottom).map { |from, to| (from + (to - from) * ratio).round }.pack("C3")
        "\x00".b + (pixel * width)
      end
      SIGNATURE + chunk("IHDR", [ width, height, 8, 2, 0, 0, 0 ].pack("NNCCCCC")) +
        chunk("IDAT", Zlib::Deflate.deflate(rows.join)) + chunk("IEND", "")
    end

    def self.chunk(type, data)
      [ data.bytesize ].pack("N") + type.b + data.b + [ Zlib.crc32(type + data) ].pack("N")
    end
    private_class_method :chunk
  end
end

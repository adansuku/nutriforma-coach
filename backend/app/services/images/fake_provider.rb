# frozen_string_literal: true

require "digest"

module Images
  # Deterministic stand-in for the image providers (NUTRI-057), used in test
  # and whenever the real provider has no API key. The same prompt and seed
  # always give the same PNG: a gradient whose colours come from a digest of
  # both, sized from the aspect ratio (320 px on the long side).
  class FakeProvider
    NAME = "fake"
    SIZES = {
      "16:9" => [ 320, 180 ], "4:3" => [ 320, 240 ], "1:1" => [ 256, 256 ],
      "3:4" => [ 240, 320 ], "9:16" => [ 180, 320 ]
    }.freeze

    def name
      NAME
    end

    def generate(request)
      width, height = SIZES.fetch(request.aspect_ratio, SIZES["16:9"])
      digest = Digest::SHA256.digest("#{request.prompt}|#{request.seed}").bytes
      Result.new(bytes: Png.gradient(width, height, top: digest[0, 3], bottom: digest[3, 3]),
                 content_type: "image/png", seed: request.seed)
    end
  end
end

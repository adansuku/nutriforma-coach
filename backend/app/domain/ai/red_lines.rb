# frozen_string_literal: true

module Ai
  # Clinical red lines of docs/06-microbiota/enfoque-microbiota.md applied to
  # AI output (NUTRI-055): no diagnosis (SIBO, SII/IBS), no low-FODMAP, no
  # interpreting microbiota tests, no promise to treat or cure. Pure Ruby.
  # Matching is accent- and case-insensitive on whole words where a stem
  # would hit food names ("queso curado" is fine, "cura" is not).
  module RedLines
    PATTERNS = [
      /fodmap/,
      /\bsibo\b/,
      /\bsii\b/,
      /\bibs\b/,
      /diagnos/,
      /\bcura(r|n|ra|ran|tiv[oa]s?)?\b/,
      /\bcure[sd]?\b/,
      /\btrata(r|ra|miento)?\s+(de\s+|para\s+)?(la\s+|una\s+|tu\s+|el\s+)?(enfermedad|patologia|sindrome)/,
      /\btreat(s|ing|ment)?\s+(of\s+|for\s+)?(a\s+|the\s+|your\s+)?(disease|illness|condition)/,
      /(test|analisis|prueba)s?\s+(de\s+)?(la\s+)?microbiota/,
      /microbiota\s+test/,
      /microbiome\s+test/
    ].freeze

    # The patterns matched by any of `texts` (nil/blank ignored).
    def self.violations(*texts)
      text = normalize(texts.flatten.compact.join(" \n "))
      PATTERNS.select { |pattern| pattern.match?(text) }
    end

    def self.violates?(*texts)
      violations(*texts).any?
    end

    def self.normalize(text)
      text.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase
    end
  end
end

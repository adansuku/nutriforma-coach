# frozen_string_literal: true

module PlanPdf
  # The brand fonts of the PDF (NUTRI-039): Barlow for the body and Barlow
  # Condensed for titles, TrueType because Prawn can't embed the web's woff2.
  #
  # `clean` writes a text with what both fonts can draw. A character they lack
  # is never just removed: «8‑12» with Word's non-breaking hyphen would print
  # as 812 repetitions.
  module Fonts
    DIRECTORY = Rails.root.join("app/assets/fonts/pdf")
    BODY = "Barlow"
    TITLE = "Barlow Condensed"
    FAMILIES = {
      BODY => { normal: "Barlow_400Regular.ttf", bold: "Barlow_700Bold.ttf" },
      TITLE => { normal: "BarlowCondensed_700Bold.ttf", bold: "BarlowCondensed_700Bold.ttf" }
    }.freeze

    # What a prescription may carry when pasted from Word or a chat.
    REPLACEMENTS = {
      "\u2011" => "-", "\u2012" => "-", "\u2015" => "-", "\u2043" => "-", "\uFE63" => "-", "\uFF0D" => "-",
      "\u2192" => "->", "\u2190" => "<-", "\u2194" => "<->", "\u21D2" => "=>", "\u27A1" => "->",
      "\u2217" => "*", "\u223C" => "~", "\u2715" => "×", "\u2716" => "×"
    }.freeze

    module_function

    def register(pdf)
      pdf.font_families.update(FAMILIES.transform_values { |styles| styles.transform_values { |file| DIRECTORY.join(file).to_s } })
      pdf.font(BODY)
    end

    # Line breaks survive; tabs and other blanks become a space.
    def clean(text)
      text.to_s.scrub("").unicode_normalize(:nfc).gsub(/\r\n?/, "\n").gsub(/[^\S\n]/, " ")
          .each_char.map { |char| drawable?(char) ? char : substitute(char) }.join
          .gsub(/ {2,}/, " ").gsub(/\n{3,}/, "\n\n").strip
    end

    def drawable?(text)
      text.each_char.all? { |char| char == "\n" || glyphs.include?(char.ord) }
    end

    # The nearest the fonts have («⅓» → «1⁄3», «㎏» → «kg»); else a letter or
    # digit leaves a «?», a mark that takes no room goes, and anything else
    # (an emoji) is a space, so what was around it never joins.
    def substitute(char)
      return REPLACEMENTS[char] if REPLACEMENTS.key?(char)
      return "" if char.match?(/[\p{M}\p{Cf}\p{Cc}]/)

      plain = char.unicode_normalize(:nfkc)
      return (char.match?(/\p{No}/) ? " #{plain}" : plain) if plain != char && drawable?(plain)

      char.match?(/[\p{L}\p{N}]/) ? "?" : " "
    end

    # Codepoints every font file has.
    def glyphs
      @glyphs ||= FAMILIES.values.flat_map(&:values).uniq.map do |file|
        TTFunk::File.open(DIRECTORY.join(file).to_s).cmap.unicode.first.code_map.reject { |_code, glyph| glyph.zero? }.keys.to_set
      end.reduce(:&)
    end
  end
end

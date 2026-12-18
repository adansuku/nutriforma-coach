# frozen_string_literal: true

module PlanPdf
  # The brand fonts of the PDF (NUTRI-039): Barlow for the body and Barlow
  # Condensed for titles, TrueType because Prawn can't embed the web's woff2.
  #
  # `clean` keeps only what both fonts can draw: an emoji or a letter of a
  # script they lack is dropped instead of printing a box.
  module Fonts
    DIRECTORY = Rails.root.join("app/assets/fonts/pdf")
    BODY = "Barlow"
    TITLE = "Barlow Condensed"
    FAMILIES = {
      BODY => { normal: "Barlow_400Regular.ttf", bold: "Barlow_700Bold.ttf" },
      TITLE => { normal: "BarlowCondensed_700Bold.ttf", bold: "BarlowCondensed_700Bold.ttf" }
    }.freeze

    module_function

    def register(pdf)
      pdf.font_families.update(FAMILIES.transform_values { |styles| styles.transform_values { |file| DIRECTORY.join(file).to_s } })
      pdf.font(BODY)
    end

    # Line breaks survive; tabs and other blanks become a space.
    def clean(text)
      text.to_s.scrub("").unicode_normalize(:nfc).gsub(/\r\n?/, "\n").gsub(/[^\S\n]/, " ")
          .each_char.select { |char| char == "\n" || glyphs.include?(char.ord) }.join
          .gsub(/ {2,}/, " ").gsub(/\n{3,}/, "\n\n").strip
    end

    # Codepoints every font file has.
    def glyphs
      @glyphs ||= FAMILIES.values.flat_map(&:values).uniq.map do |file|
        TTFunk::File.open(DIRECTORY.join(file).to_s).cmap.unicode.first.code_map.reject { |_code, glyph| glyph.zero? }.keys.to_set
      end.reduce(:&)
    end
  end
end

# frozen_string_literal: true

require "pdf/reader"

# Reads a generated PDF back (NUTRI-039).
module PdfHelpers
  # The text in drawing order, a string per written fragment: pdf-reader's own
  # layout drops spaces and narrow columns.
  class Fragments < PDF::Reader::PageTextReceiver
    def list = @list ||= []

    def show_text(string)
      list << @state.current_font.to_utf8(string)
    end

    def show_text_with_positioning(params)
      show_text(params.grep(String).join)
    end
  end

  def pdf_pages(bytes)
    PDF::Reader.new(StringIO.new(bytes)).pages
  end

  # [[fragment, …] of each page], blanks (non-breaking too) squeezed.
  def pdf_fragments(bytes)
    pdf_pages(bytes).map do |page|
      receiver = Fragments.new
      page.walk(receiver)
      receiver.list.map { |text| text.gsub(/[[:space:]]+/, " ").strip }.reject(&:empty?)
    end
  end

  def pdf_page_texts(bytes) = pdf_fragments(bytes).map { |fragments| fragments.join(" ") }
  def pdf_text(bytes) = pdf_page_texts(bytes).join(" ")
end

RSpec.configure do |config|
  config.include PdfHelpers
end

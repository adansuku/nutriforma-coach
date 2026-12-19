# frozen_string_literal: true

module Backoffice
  # Markdown of the internal manual (NUTRI-040). Kramdown lets raw HTML
  # through, so its output is always filtered with the allowlist below.
  module ManualHelper
    MANUAL_TAGS = %w[h2 h3 h4 h5 h6 p br hr ul ol li strong em del a code pre blockquote
                     table thead tbody tr th td].freeze
    MANUAL_ATTRIBUTES = %w[href title].freeze

    def manual_markdown(body)
      html = Kramdown::Document.new(body.to_s, input: "GFM", hard_wrap: false, header_offset: 1,
                                               auto_ids: false, syntax_highlighter: nil, math_engine: nil).to_html
      sanitize(html, tags: MANUAL_TAGS, attributes: MANUAL_ATTRIBUTES)
    end

    def manual_category_name(category)
      t("backoffice.manual.categories.#{category}")
    end
  end
end

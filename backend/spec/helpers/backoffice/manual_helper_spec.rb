# frozen_string_literal: true

require "rails_helper"

RSpec.describe Backoffice::ManualHelper, type: :helper do
  def render_markdown(body)
    Nokogiri::HTML5.fragment(helper.manual_markdown(body))
  end

  it "renders headings one level down, lists, links and GFM tables and fences" do
    html = render_markdown("# Title\n\n- one\n\n[doc](https://example.com)\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n```\ncode\n```\n")

    expect(html.at("h2").text).to eq("Title")
    expect(html.at("ul li").text.strip).to eq("one")
    expect(html.at("a")["href"]).to eq("https://example.com")
    expect(html.at("table td").text).to eq("1")
    expect(html.at("pre code").text).to include("code")
  end

  it "drops raw HTML, event handlers and script URLs" do
    body = <<~MD
      <script>alert(1)</script>
      <img src=x onerror="alert(2)">
      <iframe src="https://evil.test"></iframe>
      <a href="javascript:alert(3)" onclick="alert(4)">raw</a>
      [md](javascript:alert(5))
      <style>body { display: none }</style>

      Text
      {: onmouseover="alert(6)" style="x" }
    MD
    html = render_markdown(body)

    expect(html.css("script, img, iframe, style")).to be_empty
    expect(html.to_html).not_to include("javascript:", "onerror", "onclick", "onmouseover", "style=")
    expect(html.text).to include("Text")
  end

  it "ignores a template set from inside the document" do
    expect(helper.manual_markdown("{::options template=\"/etc/hostname\" /}\n\nHi").strip).to eq("<p>Hi</p>")
  end

  it "has a name for every category" do
    %i[es en].each do |locale|
      I18n.with_locale(locale) do
        ManualEntry::CATEGORIES.each do |category|
          expect(I18n.exists?("backoffice.manual.categories.#{category}")).to be(true), "#{locale} #{category}"
        end
      end
    end
  end
end

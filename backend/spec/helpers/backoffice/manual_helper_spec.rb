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

  [
    "[x](JaVaScRiPt:alert(1))",
    "[x](javascript&#58;alert(1))",
    "[x](&#x6A;avascript:alert(1))",
    '<a href="jav&#x09;ascript:alert(1)">x</a>',
    "[x](vbscript:msgbox(1))",
    "[x](data:text/html;base64,PHNjcmlwdD4=)",
    "<javascript:alert(1)>",
    '<svg onload="alert(1)"><a xlink:href="javascript:alert(1)">s</a></svg>',
    "<math><mtext><table><mglyph><style><img src=x onerror=alert(1)>",
    "{::nomarkdown}<script>alert(1)</script>{:/}",
    '<form action="/admin/sign_out" method="post"><button formaction="/x">go</button></form>',
    '<meta http-equiv="refresh" content="0;url=https://evil.test">',
    '<div data-controller="x" data-action="click->x#y" id="z" class="fixed inset-0">t</div>',
    '<a href="/x" data-turbo-method="delete">t</a>',
    "![x](https://evil.test/pixel.png)",
    "Text\n{: data-turbo-method=\"delete\" class=\"fixed\" id=\"x\" }"
  ].each do |vector|
    it "neutralizes #{vector.inspect}" do
      nodes = render_markdown(vector).css("*")

      expect(nodes.map(&:name) - described_class::MANUAL_TAGS).to be_empty
      expect(nodes.flat_map { |n| n.attribute_nodes.map(&:name) } - described_class::MANUAL_ATTRIBUTES).to be_empty
      expect(nodes.filter_map { |n| n["href"] }).to all(satisfy { |href| !href.gsub(/\s/, "").match?(/\A(javascript|vbscript|data:text\/html)/i) })
    end
  end

  # Kramdown takes options from inside the document: none may break the page.
  [
    'syntax_highlighter="rouge"',
    'syntax_highlighter="coderay"',
    'math_engine="katex"',
    'input="nope"',
    'header_offset="abc"',
    'syntax_highlighter_opts="{a"',
    'link_defs="x"',
    'auto_id_prefix="1"'
  ].each do |option|
    it "still renders when the document sets #{option}" do
      body = "{::options #{option} /}\n\n# Title\n\n~~~ruby\n1\n~~~\n\n$$x$$\n"

      expect(render_markdown(body).text).to include("Title")
    end
  end

  it "renders every seeded page without dropping any of its text" do
    Dir.glob(SeedManualEntries::DIRECTORY.join("*.md")).each do |path|
      body = File.read(path, encoding: "UTF-8").split(/^---\s*$/, 3).last
      raw = Kramdown::Document.new(body, input: "GFM", hard_wrap: false).to_html

      expect(render_markdown(body).text.squish).to eq(Nokogiri::HTML5.fragment(raw).text.squish), path
      expect(Nokogiri::HTML5.fragment(raw).css("*").map(&:name).uniq - described_class::MANUAL_TAGS - %w[h1])
        .to be_empty, path
    end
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

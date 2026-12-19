# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanPdf::Fonts do
  describe ".clean" do
    {
      "a non-breaking hyphen" => [ "8\u201112", "8-12" ],
      "a figure dash" => [ "3\u20121\u20121", "3-1-1" ],
      "an arrow" => [ "RIR 2\u21921", "RIR 2->1" ],
      "a character without a near one" => [ "5\u{1F525}6", "5 6" ],
      "an up arrow" => [ "70\u219180", "70 80" ],
      "a mixed fraction" => [ "1\u2153", "1 1\u20443" ],
      "a squared unit" => [ "20 \u338F", "20 kg" ],
      "letters of another script" => [ "\u0418\u0432\u0430\u043D", "????" ],
      "an emoji with its invisible marks" => [ "Vamos \u2764\uFE0F ya", "Vamos ya" ]
    }.each do |name, (text, printed)|
      it "never joins what surrounds #{name}" do
        expect(described_class.clean(text)).to eq(printed)
      end
    end

    it "keeps Spanish text, line breaks and the symbols the fonts have" do
      text = "Señal: ½ ración ≥ 3 × 10\n– «ñandú» 45°"

      expect(described_class.clean(text.unicode_normalize(:nfd))).to eq(text)
    end
  end
end

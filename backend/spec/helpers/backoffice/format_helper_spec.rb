# frozen_string_literal: true

require "rails_helper"

RSpec.describe Backoffice::FormatHelper, type: :helper do
  it "writes long Spanish dates, with the time only where asked" do
    time = Time.zone.local(2026, 12, 4, 9, 5)

    expect(helper.backoffice_date(time)).to eq("4 de diciembre de 2026")
    expect(helper.backoffice_date(time.to_date)).to eq("4 de diciembre de 2026")
    expect(helper.backoffice_datetime(time)).to eq("4 de diciembre de 2026 09:05")
  end

  it "writes weights with a decimal comma" do
    expect(helper.backoffice_weight(BigDecimal("81.1"))).to eq("81,1 kg")
    expect(helper.backoffice_weight(80)).to eq("80 kg")
  end

  it "shows a dash for missing values" do
    expect([ helper.backoffice_date(nil), helper.backoffice_datetime(nil), helper.backoffice_weight(nil) ])
      .to all(eq("—"))
  end

  describe "#backoffice_page_title" do
    it "appends the brand once" do
      expect(helper.backoffice_page_title("Buscar")).to eq("Buscar · Nutriforma")
      expect(helper.backoffice_page_title("Usuarios · Nutriforma")).to eq("Usuarios · Nutriforma")
      expect(helper.backoffice_page_title(nil)).to eq("Panel · Nutriforma")
    end

    it "does not escape an already escaped title again" do
      title = ERB::Util.html_escape("Sam & Co")

      expect(helper.backoffice_page_title(title)).to eq("Sam &amp; Co · Nutriforma")
    end
  end
end

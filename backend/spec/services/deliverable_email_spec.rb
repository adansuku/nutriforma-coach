# frozen_string_literal: true

require "rails_helper"

RSpec.describe DeliverableEmail do
  it "strips the address" do
    expect(described_class.parse("  ana@test.com ")).to eq("ana@test.com")
  end

  it "accepts up to 254 characters" do
    longest = "#{'a' * 245}@test.com"

    expect(longest.length).to eq(254)
    expect(described_class.parse(longest)).to eq(longest)
    expect(described_class.parse("a#{longest}")).to be_nil
  end

  [ nil, "", "   ", "not-an-email", "a\u0000b@test.com", 42 ].each do |value|
    it "gives nil for #{value.inspect}" do
      expect(described_class.parse(value)).to be_nil
    end
  end
end

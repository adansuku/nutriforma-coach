# frozen_string_literal: true

require "rails_helper"

RSpec.describe RenameOrganization do
  let(:organization) { create(:organization, name: "Club Norte") }

  def rename(name)
    described_class.new(organization, name).call
  end

  it "saves the trimmed name" do
    expect(rename("  Club Sur ").errors).to be_empty
    expect(organization.reload.name).to eq("Club Sur")
  end

  { nil => :blank, "  " => :blank, "a" * 121 => :too_long, "Club\0Sur" => :invalid }.each do |name, type|
    it "refuses #{name.inspect.truncate(20)} and leaves the organization it receives alone" do
      refused = rename(name)

      expect(refused.errors.map(&:type)).to eq([ type ])
      expect(organization.name).to eq("Club Norte")
      expect(organization.reload.name).to eq("Club Norte")
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe NoticePolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:notice) { create(:notice, user: owner) }

  it "lets the owner list, read and read all" do
    expect(described_class.new(owner, owner)).to be_index
    expect(described_class.new(owner, owner)).to be_read_all
    expect(described_class.new(owner, notice)).to be_read
  end

  it "denies another user" do
    expect(described_class.new(other, owner)).not_to be_index
    expect(described_class.new(other, owner)).not_to be_read_all
    expect(described_class.new(other, notice)).not_to be_read
  end

  it "scopes to own notices" do
    mine = notice
    create(:notice, user: other)

    expect(described_class::Scope.new(owner, Notice).resolve).to contain_exactly(mine)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanPdfPolicy do
  let(:user) { create(:user) }

  it "lets a user print only their own plan" do
    expect(described_class.new(user, user).show?).to be(true)
    expect(described_class.new(user, create(:user)).show?).to be(false)
  end

  it "does not let a coach print a client's plan through the app's endpoint" do
    link = create(:coach_client, :active)

    expect(described_class.new(link.coach, link.client).show?).to be(false)
  end
end

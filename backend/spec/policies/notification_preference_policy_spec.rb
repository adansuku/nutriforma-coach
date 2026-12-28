# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotificationPreferencePolicy do
  let(:user) { create(:user) }

  it "lets a user see and edit their own preferences" do
    expect(described_class.new(user, user)).to be_show
    expect(described_class.new(user, user)).to be_update
  end

  it "denies another user" do
    other = create(:user)

    expect(described_class.new(other, user)).not_to be_show
    expect(described_class.new(other, user)).not_to be_update
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe SessionFeedback, type: :model do
  subject(:feedback) { build(:session_feedback) }

  it { is_expected.to be_valid }
  it { is_expected.to validate_presence_of(:session_id) }
  it { is_expected.to validate_presence_of(:plan_id) }
  it { is_expected.to validate_length_of(:comment).is_at_most(1000) }

  it "accepts an RPE from 1 to 10 or none" do
    [ nil, 1, 10 ].each { |rpe| expect(build(:session_feedback, rpe: rpe)).to be_valid }
    [ 0, 11, 7.5, "hard" ].each { |rpe| expect(build(:session_feedback, rpe: rpe)).not_to be_valid }
  end

  it "is unique per user and session" do
    existing = create(:session_feedback)

    expect { create(:session_feedback, user: existing.user, session_id: existing.session_id) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "goes with the account" do
    existing = create(:session_feedback)

    expect { existing.user.destroy! }.to change(described_class, :count).by(-1)
  end

  it "keeps allow_substitutions a boolean on blocks, sessions and meals (true by default)" do
    [ build(:block), build(:session), build(:meal) ].each do |record|
      expect(record.allow_substitutions).to be(true)
      record.allow_substitutions = nil
      expect(record).not_to be_valid
    end
  end
end

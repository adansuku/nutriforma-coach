# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckinReviewPolicy do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:outsider) { create(:membership, :owner).user }
  let(:link) { coached_link(engine_plans: true, organization: organization, coach: coach) }
  let!(:review) { pending_review(link) }

  before { create(:coach_client_assistant, coach_client: link, assistant: assistant) }

  def resolve(user)
    described_class::Scope.new(user, CheckinReview).resolve.to_a
  end

  it "follows the permission matrix" do
    expectations = { owner => [ true, true ], coach => [ true, true ], assistant => [ true, false ],
                     other_coach => [ false, false ], outsider => [ false, false ], link.client => [ false, false ] }

    expectations.each do |user, (show, decide)|
      policy = described_class.new(user, review)
      expect([ policy.show?, policy.decide? ]).to eq([ show, decide ])
      expect(resolve(user)).to eq(show ? [ review ] : [])
    end
  end

  it "answers index? for members only" do
    expect(described_class.new(assistant, organization).index?).to be(true)
    expect(described_class.new(outsider, organization).index?).to be(false)
  end

  it "closes the reviews of an archived link" do
    link.update!(status: "archived")

    expect(resolve(owner)).to be_empty
    expect(described_class.new(owner, review.reload).show?).to be(false)
  end
end

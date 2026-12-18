# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Access do
  let(:organization) { create(:organization) }
  let(:published) { create(:recipe, :private_item, organization: organization) }
  let(:draft) { create(:recipe, :private_item, :draft, organization: organization) }
  let(:global) { create(:recipe) }

  def member(role)
    create(:membership, role: role, organization: organization).user
  end

  describe ".can_generate?" do
    it "follows generate_ai: owner and coach everything, assistant drafts, others nothing" do
      expect([ member("owner"), member("coach") ].map { |u| described_class.can_generate?(u, published) })
        .to eq([ true, true ])
      assistant = member("assistant")
      expect(described_class.can_generate?(assistant, draft)).to be(true)
      expect(described_class.can_generate?(assistant, published)).to be(false)
      expect(described_class.can_generate?(create(:user), published)).to be(false)
      expect(described_class.can_generate?(member("owner"), global)).to be(false)
    end

    it "gives staff the global catalog only, and a support actor the owner's rights in its organization" do
      admin = create(:admin)
      expect(described_class.can_generate?(admin, global)).to be(true)
      expect(described_class.can_generate?(admin, published)).to be(false)
      support = SupportActor.new(admin: admin, organization: organization)
      expect(described_class.can_generate?(support, published)).to be(true)
      expect(described_class.can_generate?(support, create(:recipe, :private_item))).to be(false)
    end
  end

  describe ".can_review?" do
    it "is whoever may update the item: assistants drafts only, never global items" do
      owner = member("owner")
      assistant = member("assistant")
      coach = member("coach")
      expect(described_class.can_review?(owner, published)).to be(true)
      expect(described_class.can_review?(assistant, draft)).to be(true)
      expect(described_class.can_review?(assistant, published)).to be(false)
      expect(described_class.can_review?(coach, published)).to be(true) # editing without changing the status
      expect(described_class.can_review?(owner, global)).to be(false)
      expect(described_class.can_review?(create(:user), published)).to be(false)
    end

    it "lets staff review global items only" do
      admin = create(:admin)

      expect(described_class.can_review?(admin, global)).to be(true)
      expect(described_class.can_review?(admin, published)).to be(false)
    end
  end
end

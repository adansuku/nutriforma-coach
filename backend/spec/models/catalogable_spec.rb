# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: ownership shared by the three catalog models. `organization_id`
# NULL is the global catalog; a value is a private library item.
RSpec.describe Catalogable do
  { Exercise => :exercise, Recipe => :recipe, Food => :food }.each do |model, factory|
    describe model, type: :model do
      subject { build(factory) }

      let(:organization) { create(:organization) }
      let(:other_organization) { create(:organization) }

      it { is_expected.to belong_to(:organization).optional }
      it { is_expected.to belong_to(:created_by).class_name("User").optional }
      it { is_expected.to have_many(:library_favorites).dependent(:delete_all) }

      it "is global by default" do
        expect(build(factory)).to be_global
        expect(create(factory, :private_item)).not_to be_global
      end

      describe ".global" do
        it "returns only items without an organization, whatever their status" do
          published = create(factory)
          draft = create(factory, status: "draft")
          create(factory, organization: organization)

          expect(model.global).to contain_exactly(published, draft)
        end
      end

      describe ".library_for" do
        it "returns the published global catalog plus every item of the organization" do
          global_published = create(factory)
          create(factory, status: "draft")
          own_published = create(factory, organization: organization)
          own_draft = create(factory, organization: organization, status: "draft")
          create(factory, organization: other_organization)

          expect(model.library_for(organization))
            .to contain_exactly(global_published, own_published, own_draft)
        end

        it "chains with other scopes" do
          create(factory)
          own = create(factory, organization: organization)

          expect(model.library_for(organization).where.not(organization_id: nil)).to contain_exactly(own)
        end
      end

      it "nullifies created_by when the author's account is deleted" do
        author = create(:user)
        item = create(factory, organization: organization, created_by: author)

        author.destroy!

        expect(item.reload.created_by_id).to be_nil
      end

      it "deletes its favorites when destroyed" do
        item = create(factory, organization: organization)
        create(:library_favorite, item: item)

        expect { item.destroy! }.to change(LibraryFavorite, :count).by(-1)
      end
    end
  end
end

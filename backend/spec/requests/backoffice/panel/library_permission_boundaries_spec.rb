# frozen_string_literal: true

require "rails_helper"

# Permission cells of the coach panel library and blocks (NUTRI-051) not
# pinned elsewhere: the assistant never deletes (not even their own draft),
# the owner publishes and unpublishes anyone's items, and the role checked
# is the one in the active organization, not in any other the user joined.
RSpec.describe "Coach panel library and blocks permission boundaries", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }

  describe "an assistant's own drafts" do
    it "may be edited but never deleted" do
      block = create(:block, organization: organization, created_by: assistant, name: "Mi borrador")
      exercise = create(:exercise, :private_item, :draft, organization: organization, created_by: assistant)
      sign_in_coach(assistant)

      get "/admin/panel/blocks/#{block.id}/edit"
      expect(response).to have_http_status(:ok)

      delete "/admin/panel/blocks/#{block.id}"
      expect(response).to have_http_status(:forbidden)
      delete "/admin/panel/library/exercises/#{exercise.id}"
      expect(response).to have_http_status(:forbidden)
      expect([ Block.exists?(block.id), Exercise.exists?(exercise.id) ]).to eq([ true, true ])
    end

    it "includes recipes: editable, never deleted nor published by the assistant (NUTRI-052)" do
      recipe = create(:recipe, :private_item, :draft, organization: organization, created_by: assistant, name: "Mi receta")
      sign_in_coach(assistant)

      get "/admin/panel/library/recipes/#{recipe.id}/edit"
      expect(response).to have_http_status(:ok)
      delete "/admin/panel/library/recipes/#{recipe.id}"
      expect(response).to have_http_status(:forbidden)
      patch "/admin/panel/library/recipes/#{recipe.id}", params: { recipe: { status: "published" } }
      expect(response).to have_http_status(:forbidden)
      expect(recipe.reload).to have_attributes(status: "draft", name: "Mi receta")
    end

    it "may not be published by the assistant who made them" do
      block = create(:block, organization: organization, created_by: assistant, name: "Mi borrador")
      sign_in_coach(assistant)

      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Mi borrador", status: "published" } }

      expect(response).to have_http_status(:forbidden)
      expect(block.reload.status).to eq("draft")
    end
  end

  describe "the owner" do
    it "publishes and unpublishes another coach's block" do
      block = create(:block, organization: organization, created_by: coach, name: "Ajena")
      sign_in_coach(owner)

      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Ajena", status: "published" } }
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(block.reload.status).to eq("published")

      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Ajena", status: "draft" } }
      expect(block.reload.status).to eq("draft")
    end

    it "publishes another coach's exercise and sees the status control on its form" do
      exercise = create(:exercise, :private_item, :draft, organization: organization, created_by: coach, name: "Plancha")
      sign_in_coach(owner)

      get "/admin/panel/library/exercises/#{exercise.id}/edit"
      expect(Nokogiri::HTML(response.body).at_css("[name='exercise[status]']")).to be_present

      patch "/admin/panel/library/exercises/#{exercise.id}", params: { exercise: { status: "published" } }
      expect(response).to redirect_to("/admin/panel/library/exercises")
      expect(exercise.reload.status).to eq("published")
    end
  end

  describe "the owner on recipes (NUTRI-052)" do
    it "publishes another coach's recipe and sees the status control on its form" do
      recipe = create(:recipe, :private_item, :draft, organization: organization, created_by: coach, name: "Hummus")
      sign_in_coach(owner)

      get "/admin/panel/library/recipes/#{recipe.id}/edit"
      expect(Nokogiri::HTML(response.body).at_css("[name='recipe[status]']")).to be_present

      patch "/admin/panel/library/recipes/#{recipe.id}", params: { recipe: { status: "published" } }
      expect(response).to redirect_to("/admin/panel/library/recipes")
      expect(recipe.reload.status).to eq("published")
    end
  end

  describe "a user in two organizations" do
    let(:other_organization) { create(:organization) }
    let(:user) do
      create(:membership, :assistant, organization: organization).user.tap do |member|
        create(:membership, :owner, organization: other_organization, user: member)
      end
    end

    it "acts with the active organization's role and can't reach the other's blocks" do
      own = create(:block, organization: organization, created_by: coach, name: "Del club")
      elsewhere = create(:block, organization: other_organization, created_by: user, name: "Del otro club")
      sign_in_coach(user)

      delete "/admin/panel/blocks/#{own.id}"
      expect(response).to have_http_status(:forbidden)

      get "/admin/panel/blocks/#{elsewhere.id}/edit"
      expect(response).to have_http_status(:not_found)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_week" }
      expect(response.body).to include("Del club")
      expect(response.body).not_to include("Del otro club")
      expect(Block.where(id: [ own.id, elsewhere.id ]).count).to eq(2)
    end

    it "can't reach the other organization's recipes or foods (NUTRI-052)" do
      elsewhere = create(:recipe, :private_item, organization: other_organization, created_by: user, name: "Receta del otro club")
      create(:food, :private_item, organization: other_organization, name: "Alimento del otro club")
      sign_in_coach(user)

      get "/admin/panel/library/recipes/#{elsewhere.id}/edit"
      expect(response).to have_http_status(:not_found)
      get "/admin/panel/library/recipes"
      expect(response.body).not_to include("Receta del otro club")
      get "/admin/panel/library/recipes/picker/foods"
      expect(response.body).not_to include("Alimento del otro club")
    end
  end
end

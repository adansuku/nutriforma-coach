# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: the edit_library / publish_library cells of
# Organizations::PermissionMatrix pinned at REQUEST level, every role × every
# library endpoint, plus the route wiring of the three kinds. 404 = out of
# scope (not a member, another organization), 403 = member without
# permission. A denied request never changes anything.
RSpec.describe "Library permission matrix (request level)", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:creator) { member("coach") }
  let(:colleague) { member("coach") }
  let(:assistant) { member("assistant") }
  # A coach who owns another organization: no role in this one.
  let(:outsider) { create(:membership, :owner, organization: create(:organization)).user }
  # A solo athlete account (no membership anywhere).
  let(:athlete) { create(:user) }
  # An athlete coached by this organization: a client, never a member.
  let(:client) { create(:coach_client, :active, organization: organization, coach: creator).client }

  let(:global_food) { create(:food, kcal_100g: 200) }

  def member(role, org = organization)
    create(:membership, organization: org, role: role).user
  end

  def base(kind = :recipes)
    "/v1/organizations/#{organization.id}/library/#{kind}"
  end

  def denied_body(status)
    { 403 => I18n.t("errors.not_authorized"), 404 => I18n.t("errors.not_found") }.fetch(status)
  end

  # Fingerprint of everything a library request may touch.
  def snapshot(item)
    [ Recipe.count, Exercise.count, Food.count, RecipeFood.count, LibraryFavorite.count,
      item.class.find(item.id).attributes ]
  end

  describe "recipes: every role × every endpoint" do
    let!(:recipe) do
      create(:recipe, :draft, name: "Creator draft", organization: organization, created_by: creator).tap do |r|
        create(:recipe_food, recipe: r, food: global_food, quantity_g: 100)
      end
    end
    let(:new_recipe) { { name: "New one", base_servings: 1, foods: [ { food_id: global_food.id, quantity_g: 50 } ] } }

    def perform(action, user)
      headers = auth_header_for(user)
      item_path = "#{base}/#{recipe.id}"
      case action
      when :index then get base, headers: headers
      when :show then get item_path, headers: headers
      when :create_draft then post base, params: new_recipe, headers: headers, as: :json
      when :create_published then post base, params: new_recipe.merge(status: "published"), headers: headers, as: :json
      when :rename then patch item_path, params: { name: "Renamed" }, headers: headers, as: :json
      when :publish then patch item_path, params: { status: "published" }, headers: headers, as: :json
      when :destroy then delete item_path, headers: headers
      when :duplicate then post "#{item_path}/duplicate", headers: headers
      when :add_favorite then put "#{item_path}/favorite", headers: headers
      when :remove_favorite
        create(:library_favorite, user: user, item: recipe)
        delete "#{item_path}/favorite", headers: headers
      end
    end

    roles = %i[owner creator colleague assistant outsider athlete client]
    matrix = {
      index: [ 200, 200, 200, 200, 404, 404, 404 ],
      show: [ 200, 200, 200, 200, 404, 404, 404 ],
      create_draft: [ 201, 201, 201, 201, 404, 404, 404 ],
      create_published: [ 201, 201, 201, 403, 404, 404, 404 ],
      rename: [ 200, 200, 200, 200, 404, 404, 404 ],
      publish: [ 200, 200, 403, 403, 404, 404, 404 ],
      destroy: [ 204, 204, 403, 403, 404, 404, 404 ],
      duplicate: [ 201, 201, 201, 201, 404, 404, 404 ],
      add_favorite: [ 200, 200, 200, 200, 404, 404, 404 ],
      remove_favorite: [ 200, 200, 200, 200, 404, 404, 404 ]
    }

    matrix.each do |action, statuses|
      roles.zip(statuses).each do |role, expected|
        it "#{action} as #{role} → #{expected}" do
          user = public_send(role)
          before = snapshot(recipe) if expected >= 400

          perform(action, user)

          expect(response).to have_http_status(expected)
          next unless expected >= 400

          expect(response.parsed_body["error"]).to eq(denied_body(expected))
          # The favorite the example seeded for remove_favorite is the only
          # allowed difference: it must still be there.
          after = snapshot(recipe)
          after[4] -= 1 if action == :remove_favorite
          expect(after).to eq(before)
        end
      end
    end

    it "applies what each allowed action says" do
      perform(:publish, creator)
      expect(recipe.reload.status).to eq("published")

      perform(:add_favorite, colleague)
      expect(LibraryFavorite.where(user: colleague, item: recipe)).to exist

      perform(:remove_favorite, assistant)
      expect(LibraryFavorite.where(user: assistant, item: recipe)).not_to exist

      perform(:duplicate, assistant)
      expect(Recipe.find(response.parsed_body["id"]))
        .to have_attributes(copied_from_id: recipe.id, created_by_id: assistant.id, status: "draft")

      perform(:destroy, owner)
      expect(Recipe.exists?(recipe.id)).to be(false)
    end
  end

  describe "recipes: a published item of the organization" do
    let!(:recipe) { create(:recipe, name: "Published", organization: organization, created_by: creator) }

    {
      # role => [rename, unpublish, destroy]
      owner: [ 200, 200, 204 ],
      creator: [ 200, 200, 204 ],
      colleague: [ 200, 403, 403 ],
      assistant: [ 403, 403, 403 ]
    }.each do |role, (rename, unpublish, destroy)|
      it "#{role}: rename → #{rename}, unpublish → #{unpublish}, delete → #{destroy}" do
        headers = auth_header_for(public_send(role))
        item_path = "#{base}/#{recipe.id}"

        patch item_path, params: { status: "draft" }, headers: headers, as: :json
        expect(response).to have_http_status(unpublish)
        expect(recipe.reload.status).to eq(unpublish == 200 ? "draft" : "published")
        recipe.update!(status: "published")

        patch item_path, params: { name: "Renamed" }, headers: headers, as: :json
        expect(response).to have_http_status(rename)
        expect(recipe.reload.name).to eq(rename == 200 ? "Renamed" : "Published")

        delete item_path, headers: headers
        expect(response).to have_http_status(destroy)
        expect(Recipe.exists?(recipe.id)).to be(destroy != 204)
      end
    end
  end

  # Route wiring: each kind reaches its own controller for all 8 actions; a
  # member with permission succeeds, a non-member and a plain athlete get 404.
  {
    exercises: { model: Exercise, factory: :exercise,
                 body: { name: "Jab", type: "technique", sport: "boxing", level: "beginner" } },
    recipes: { model: Recipe, factory: :recipe, body: { name: "Bowl", base_servings: 1 } },
    foods: { model: Food, factory: :food, body: { name: "Kéfir", kcal_100g: 60, allergens: %w[lactosa] } }
  }.each do |kind, config|
    describe "#{kind}: route wiring" do
      let!(:item) { create(config[:factory], status: "draft", organization: organization, created_by: owner) }

      def run_all(kind, item, body, headers)
        path = base(kind)
        [
          -> { get path, headers: headers },
          -> { get "#{path}/#{item.id}", headers: headers },
          -> { post path, params: body, headers: headers, as: :json },
          -> { patch "#{path}/#{item.id}", params: { name: "Renamed" }, headers: headers, as: :json },
          -> { post "#{path}/#{item.id}/duplicate", headers: headers },
          -> { put "#{path}/#{item.id}/favorite", headers: headers },
          -> { delete "#{path}/#{item.id}/favorite", headers: headers },
          -> { delete "#{path}/#{item.id}", headers: headers }
        ].map do |request|
          request.call
          response.status
        end
      end

      it "owner: every action succeeds on #{kind}" do
        statuses = run_all(kind, item, config[:body], auth_header_for(owner))

        expect(statuses).to eq([ 200, 200, 201, 200, 201, 200, 200, 204 ])
        expect(config[:model].exists?(item.id)).to be(false)
        expect(config[:model].where(organization: organization, name: config[:body][:name], created_by: owner))
          .to exist
      end

      %i[outsider athlete].each do |role|
        it "#{role}: every action is 404 on #{kind} and nothing changes" do
          before = snapshot(item)

          statuses = run_all(kind, item, config[:body], auth_header_for(public_send(role)))

          expect(statuses).to all(eq(404))
          expect(snapshot(item)).to eq(before)
        end
      end

      it "requires authentication for every action on #{kind}" do
        expect(run_all(kind, item, config[:body], {})).to all(eq(401))
      end
    end
  end

  # The publish_library cell for exercises and foods: same rules as recipes.
  %i[exercise food].each do |factory|
    kind = :"#{factory}s"

    it "#{kind}: assistant can't create published, colleague can't publish or delete the creator's draft" do
      item = create(factory, status: "draft", organization: organization, created_by: creator)
      body = { name: "X", status: "published" }

      post base(kind), params: body, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:forbidden)

      patch "#{base(kind)}/#{item.id}", params: { status: "published" }, headers: auth_header_for(colleague), as: :json
      expect(response).to have_http_status(:forbidden)

      delete "#{base(kind)}/#{item.id}", headers: auth_header_for(colleague)
      expect(response).to have_http_status(:forbidden)

      item.update!(status: "published")
      patch "#{base(kind)}/#{item.id}", params: { name: "By assistant" }, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:forbidden)

      expect(item.reload).to have_attributes(status: "published", name: item.name)
      expect(item.class.where(name: "X")).not_to exist
    end
  end
end

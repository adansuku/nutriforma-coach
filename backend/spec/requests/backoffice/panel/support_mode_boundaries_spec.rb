# frozen_string_literal: true

require "rails_helper"

# Staff support mode (NUTRI-075), the boundaries support_mode_spec.rb leaves
# open: every remaining panel write in support mode, writes that fail or are
# refused (no event), the session edges (sign-out, deleted organization,
# signing in as a coach) and what a null author / inviter means downstream
# for the organization's own members and athletes.
RSpec.describe "Staff support mode boundaries", type: :request do
  let(:admin) { create(:admin, email: "sara@nutriforma.test") }
  let(:organization) { create(:organization, name: "Estudio Vidal") }
  let(:other) { create(:organization, name: "Club Ajeno") }
  let!(:owner_membership) { create(:membership, :owner, organization: organization, created_at: 2.days.ago) }
  let(:owner) { owner_membership.user }
  let!(:coach_membership) { create(:membership, organization: organization, role: "coach", created_at: 1.day.ago) }
  let(:coach) { coach_membership.user }
  let!(:block) { create(:block, organization: organization, name: "Fuerza base", created_by: coach) }
  let!(:exercise) { create(:exercise, :private_item, :draft, organization: organization, name: "Plancha del estudio") }
  let!(:recipe) { create(:recipe, :private_item, :draft, organization: organization, name: "Avena del estudio") }

  def enter_support(org = organization)
    sign_in admin, scope: :admin
    post "/admin/organizations/#{org.id}/support"
  end

  def last_event
    SupportEvent.recent.first
  end

  def page
    Nokogiri::HTML(response.body)
  end

  describe "the remaining writes, each audited" do
    before { enter_support }

    it "duplicates an exercise and a recipe with no author, recorded as their creation" do
      post "/admin/panel/library/exercises/#{exercise.id}/duplicate"
      copy = Exercise.where(copied_from_id: exercise.id).sole
      expect(response).to redirect_to("/admin/panel/library/exercises/#{copy.id}/edit")
      expect(copy).to have_attributes(created_by_id: nil, organization: organization)
      expect(last_event).to have_attributes(action: "create", resource_type: "Exercise", resource_id: copy.id,
                                            detail: "library_exercises#duplicate", admin: admin)

      post "/admin/panel/library/recipes/#{recipe.id}/duplicate"
      copy = Recipe.where(copied_from_id: recipe.id).sole
      expect(copy.created_by_id).to be_nil
      expect(last_event).to have_attributes(action: "create", resource_type: "Recipe", resource_id: copy.id,
                                            detail: "library_recipes#duplicate")
    end

    it "records a recipe update and an exercise delete" do
      patch "/admin/panel/library/recipes/#{recipe.id}", params: { recipe: { name: "Avena con fruta", base_servings: "1" } }
      expect(recipe.reload.name).to eq("Avena con fruta")
      expect(last_event).to have_attributes(action: "update", resource_type: "Recipe", resource_id: recipe.id,
                                            detail: "library_recipes#update")

      expect { delete "/admin/panel/library/exercises/#{exercise.id}" }.to change(Exercise, :count).by(-1)
      expect(last_event).to have_attributes(action: "destroy", resource_type: "Exercise", resource_id: exercise.id,
                                            detail: "library_exercises#destroy")
    end

    it "records scaling a block in place as its update" do
      day = create(:block, :nutrition_day, organization: organization, name: "Día")
      create(:block_recipe, block: day, recipe: create(:recipe, kcal: 500), servings: 1, meal_type: "lunch", position: 0)

      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000", in_place: "1", version: day.version }

      expect(response).to redirect_to("/admin/panel/blocks/#{day.id}/edit")
      expect(day.reload.target).to eq("kcal" => 2000)
      expect(last_event).to have_attributes(action: "update", resource_type: "Block", resource_id: day.id,
                                            detail: "blocks#scale")
    end

    it "removes another owner's membership" do
      second_owner = create(:membership, :owner, organization: organization)

      delete "/admin/panel/memberships/#{second_owner.id}"

      expect(Membership).not_to exist(second_owner.id)
      expect(last_event).to have_attributes(action: "destroy", resource_type: "Membership", resource_id: second_owner.id,
                                            detail: "memberships#destroy")
    end

    it "refuses every favorite verb on both libraries (403), writing nothing" do
      expect do
        [
          [ :put, "/admin/panel/library/recipes/#{recipe.id}/favorite" ],
          [ :delete, "/admin/panel/library/exercises/#{exercise.id}/favorite" ]
        ].each do |verb, path|
          public_send(verb, path)
          expect(response).to have_http_status(:forbidden), "expected #{verb.upcase} #{path} to be a 403"
        end
      end.not_to change { [ LibraryFavorite.count, SupportEvent.count ] }
    end
  end

  describe "writes that fail or are refused leave no event" do
    before { enter_support }

    it "a block in use that can't be deleted" do
      week = create(:block, :week, organization: organization, name: "Semana base")
      create(:block_slot, parent_block: week, child_block: block, day_offset: 0, position: 0)

      expect { delete "/admin/panel/blocks/#{block.id}" }.not_to change(SupportEvent, :count)

      expect(Block).to exist(block.id)
      expect(response).to redirect_to("/admin/panel/blocks?kind=training_session")
    end

    it "an exercise or a recipe in use that can't be deleted" do
      create(:session_exercise, exercise: exercise)
      create(:meal, recipe: recipe)

      expect do
        delete "/admin/panel/library/exercises/#{exercise.id}"
        delete "/admin/panel/library/recipes/#{recipe.id}"
      end.not_to change(SupportEvent, :count)

      expect(Exercise).to exist(exercise.id)
      expect(Recipe).to exist(recipe.id)
    end

    it "a stale block update (409)" do
      block.update!(version: 3)

      expect do
        patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Mi versión", version: "2" } }
      end.not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:conflict)
      expect(block.reload.name).to eq("Fuerza base")
    end

    it "invalid library forms (422)" do
      expect do
        post "/admin/panel/library/exercises", params: { exercise: { name: "", type: "strength" } }
        expect(response).to have_http_status(:unprocessable_content)
        patch "/admin/panel/library/recipes/#{recipe.id}", params: { recipe: { name: "" } }
        expect(response).to have_http_status(:unprocessable_content)
      end.not_to change(SupportEvent, :count)
    end

    it "demoting or removing the last owner (422)" do
      expect do
        patch "/admin/panel/memberships/#{owner_membership.id}", params: { membership: { role: "coach" } }
        expect(response).to have_http_status(:unprocessable_content)
        delete "/admin/panel/memberships/#{owner_membership.id}"
        expect(response).to have_http_status(:unprocessable_content)
      end.not_to change(SupportEvent, :count)
      expect(owner_membership.reload.role).to eq("owner")
    end

    it "revoking an invitation that is no longer pending (422)" do
      invitation = create(:invitation, :expired, organization: organization)

      expect { delete "/admin/panel/invitations/#{invitation.id}" }.not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "archiving a client link that is already archived (422)" do
      archived = create(:coach_client, :archived, organization: organization, coach: coach)

      expect { post "/admin/panel/clients/#{archived.id}/archive" }.not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "inviting a client for a coach of another organization (422)" do
      foreign_coach = create(:membership, :owner, organization: other).user

      expect do
        post "/admin/panel/clients", params: { client: { email: "nueva@estudio.test", coach_id: foreign_coach.id } }
      end.not_to change { [ SupportEvent.count, CoachClient.count ] }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "other organizations" do
    let!(:foreign_block) { create(:block, organization: other) }
    let!(:foreign_exercise) { create(:exercise, :private_item, organization: other, name: "Ejercicio ajeno") }
    let!(:foreign_recipe) { create(:recipe, :private_item, organization: other, name: "Receta ajena") }
    let!(:foreign_invitation) { create(:invitation, organization: other) }

    before { enter_support }

    it "are a 404 for the rest of the writes, changing and recording nothing" do
      requests = [
        [ :post, "/admin/panel/blocks/#{foreign_block.id}/duplicate" ],
        [ :post, "/admin/panel/blocks/#{foreign_block.id}/scale" ],
        [ :post, "/admin/panel/library/exercises/#{foreign_exercise.id}/duplicate" ],
        [ :patch, "/admin/panel/library/exercises/#{foreign_exercise.id}" ],
        [ :put, "/admin/panel/library/exercises/#{foreign_exercise.id}/favorite" ],
        [ :patch, "/admin/panel/library/recipes/#{foreign_recipe.id}" ],
        [ :delete, "/admin/panel/library/recipes/#{foreign_recipe.id}" ],
        [ :post, "/admin/panel/library/recipes/#{foreign_recipe.id}/duplicate" ],
        [ :delete, "/admin/panel/invitations/#{foreign_invitation.id}" ],
        [ :get, "/admin/panel/library/recipes/#{foreign_recipe.id}/edit" ]
      ]

      expect do
        requests.each do |verb, path|
          public_send(verb, path, params: { exercise: { name: "x" }, recipe: { name: "x" } })
          expect(response).to have_http_status(:not_found), "expected #{verb.upcase} #{path} to be a 404"
        end
      end.not_to change { [ SupportEvent.count, Block.count, Exercise.count, Recipe.count, LibraryFavorite.count ] }
      expect(foreign_invitation.reload.status).to eq("pending")
      expect([ foreign_exercise.reload.name, foreign_recipe.reload.name ]).to eq([ "Ejercicio ajeno", "Receta ajena" ])
    end

    it "never list their blocks or library items" do
      foreign_block.update!(name: "Bloque ajeno")

      get "/admin/panel/blocks"
      expect(response.body).not_to include("Bloque ajeno")
      get "/admin/panel/library/exercises"
      expect(response.body).not_to include("Ejercicio ajeno")
      get "/admin/panel/library/recipes"
      expect(response.body).not_to include("Receta ajena")
    end
  end

  describe "session edges" do
    it "needs a signed-in admin to enter" do
      expect { post "/admin/organizations/#{organization.id}/support" }.not_to change(SupportEvent, :count)

      expect(response).to redirect_to("/admin/sign_in")
    end

    it "records no exit when the admin signs out without support mode" do
      sign_in admin, scope: :admin

      expect { delete "/admin/sign_out" }.not_to change(SupportEvent, :count)
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "signs out cleanly when the open organization was deleted meanwhile" do
      empty = create(:organization, name: "Efímera")
      enter_support(empty)
      empty.destroy!

      expect { delete "/admin/sign_out" }.not_to change(SupportEvent, :count)
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "writes nothing in an organization deleted meanwhile, and the exit goes home" do
      empty = create(:organization, name: "Efímera")
      enter_support(empty)
      empty.destroy!

      expect do
        post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Huérfano" } }
      end.not_to change { [ SupportEvent.count, Block.count ] }
      expect(response).to redirect_to("/admin")
      expect(session[:support_organization_id]).to be_nil

      expect { delete "/admin/panel/support" }.not_to change(SupportEvent, :count)
      expect(response).to redirect_to("/admin")
    end

    it "keeps the admin (and the mode) when coach credentials are posted to the sign-in form" do
      enter_support

      post "/admin/sign_in", params: { admin: { email: coach.email, password: "password123" } }

      get "/admin/panel"
      expect(response).to have_http_status(:ok)
      expect(page.at_css("#support-bar")).to be_present
      expect(response.body).to include("Estudio Vidal")
    end

    it "is ignored by a coach holding a leftover key: leaving records nothing" do
      enter_support
      sign_in create(:membership, :owner, organization: other).user, scope: :coach

      expect { delete "/admin/panel/support" }.not_to change(SupportEvent, :count)
      expect(response).to redirect_to("/admin/panel")
    end
  end

  describe "null author left by staff, seen by the organization's members" do
    before do
      enter_support
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Bloque del staff" } }
      post "/admin/panel/library/exercises", params: { exercise: { name: "Ejercicio del staff", type: "strength" } }
      delete "/admin/panel/support"
      delete "/admin/sign_out"
    end

    let(:staff_block) { Block.find_by!(name: "Bloque del staff") }
    let(:staff_exercise) { Exercise.find_by!(name: "Ejercicio del staff") }

    it "lets a coach list and open them, but not delete them (only an owner may)" do
      expect([ staff_block.created_by_id, staff_exercise.created_by_id ]).to eq([ nil, nil ])
      sign_in_coach(coach)

      [ "/admin/panel/blocks", "/admin/panel/blocks/#{staff_block.id}/edit", "/admin/panel/blocks?mine=true",
        "/admin/panel/library/exercises", "/admin/panel/library/exercises/#{staff_exercise.id}/edit" ].each do |path|
        get path
        expect(response).to have_http_status(:ok), "expected GET #{path} to render, got #{response.status}"
      end

      delete "/admin/panel/blocks/#{staff_block.id}"
      expect(response).to have_http_status(:forbidden)
      delete "/admin/panel/library/exercises/#{staff_exercise.id}"
      expect(response).to have_http_status(:forbidden)
      expect([ Block.exists?(staff_block.id), Exercise.exists?(staff_exercise.id) ]).to eq([ true, true ])
    end

    it "lets the owner delete them" do
      sign_in_coach(owner)

      delete "/admin/panel/blocks/#{staff_block.id}"
      delete "/admin/panel/library/exercises/#{staff_exercise.id}"

      expect([ Block.exists?(staff_block.id), Exercise.exists?(staff_exercise.id) ]).to eq([ false, false ])
    end
  end

  describe "null inviter left by staff" do
    before do
      enter_support
      post "/admin/panel/invitations", params: { invitation: { email: "nuevo@estudio.test", role: "coach" } }
      post "/admin/panel/clients", params: { client: { email: "luis@estudio.test" } }
    end

    let(:invitation) { Invitation.find_by!(email: "nuevo@estudio.test") }
    let(:client_link) { CoachClient.find_by!(email: "luis@estudio.test") }

    it "is shown as staff on the organization's staff page" do
      delete "/admin/panel/support"
      follow_redirect!

      row = page.css("tr").find { |tr| tr.text.include?("nuevo@estudio.test") }
      expect(row.text).to include(I18n.t("backoffice.organizations.show.invited_by_staff"))
    end

    it "renders for the owner in settings and the client page" do
      delete "/admin/sign_out"
      sign_in_coach(owner)

      get "/admin/panel/settings"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("nuevo@estudio.test")
      get "/admin/panel/clients/#{client_link.id}"
      expect(response).to have_http_status(:ok)
    end

    it "is accepted by the invited member through the API" do
      user = create(:user, email: "nuevo@estudio.test")

      post "/v1/invitations/#{invitation.token}/accept", headers: auth_header_for(user), as: :json

      expect(response).to have_http_status(:success)
      expect(organization.memberships.find_by(user: user)&.role).to eq("coach")
    end

    it "is accepted by the invited athlete through the API, as the owner's client" do
      athlete = create(:user, email: "luis@estudio.test")

      post "/v1/client-invitations/#{client_link.code}/accept", headers: auth_header_for(athlete), as: :json

      expect(response).to have_http_status(:created)
      expect(client_link.reload).to have_attributes(status: "active", client: athlete, coach: owner, invited_by_id: nil)
    end
  end
end

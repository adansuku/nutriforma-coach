# frozen_string_literal: true

require "rails_helper"

# Staff support mode (NUTRI-075): an Admin opens an organization's coach panel
# from the staff side and works there with its owner's rights, every write
# audited as a SupportEvent; nothing of another organization is reachable.
RSpec.describe "Staff support mode in the coach panel", type: :request do
  let(:admin) { create(:admin, name: "Sara Staff", email: "sara@nutriforma.test") }
  let(:organization) { create(:organization, name: "Estudio Vidal") }
  let(:other) { create(:organization, name: "Club Ajeno") }
  let!(:owner) { create(:membership, :owner, organization: organization, created_at: 2.days.ago).user }
  let!(:coach_membership) { create(:membership, organization: organization, role: "coach", created_at: 1.day.ago) }
  let(:coach) { coach_membership.user }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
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

  describe "entering" do
    it "records enter and opens the organization's panel" do
      expect { enter_support }.to change(SupportEvent, :count).by(1)

      expect(response).to redirect_to("/admin/panel")
      expect(last_event).to have_attributes(admin: admin, organization: organization, action: "enter")
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Estudio Vidal")
    end

    it "records exit of the organization open before when switching to another one" do
      enter_support
      other_owner = create(:membership, :owner, organization: other).user

      post "/admin/organizations/#{other.id}/support"

      expect(SupportEvent.order(:created_at).pluck(:organization_id, :action))
        .to eq([ [ organization.id, "enter" ], [ organization.id, "exit" ], [ other.id, "enter" ] ])
      follow_redirect!
      expect(response.body).to include("Club Ajeno")
      expect(other_owner).to be_present
    end

    it "does not record a second entry into the organization already open" do
      enter_support

      expect { post "/admin/organizations/#{organization.id}/support" }.not_to change(SupportEvent, :count)
      expect(response).to redirect_to("/admin/panel")
    end

    it "is a 404 for an organization that doesn't exist" do
      sign_in admin, scope: :admin

      post "/admin/organizations/#{SecureRandom.uuid}/support"

      expect(response).to have_http_status(:not_found)
      expect(session[:support_organization_id]).to be_nil
    end

    it "can't be used by a coach: back to their own panel, no key and no event" do
      sign_in_coach(coach)

      expect { post "/admin/organizations/#{other.id}/support" }.not_to change(SupportEvent, :count)

      expect(response).to redirect_to("/admin/panel")
      expect(session[:support_organization_id]).to be_nil
      get "/admin/panel"
      expect(response.body).to include("Estudio Vidal")
      expect(response.body).not_to include("Club Ajeno")
    end

    it "keeps staff without support mode out of the panel" do
      sign_in admin, scope: :admin

      get "/admin/panel"

      expect(response).to redirect_to("/admin")
    end

    it "is ignored by a coach session holding a leftover key" do
      enter_support
      sign_in create(:membership, :owner, organization: other).user, scope: :coach

      get "/admin/panel"
      expect(response.body).to include("Club Ajeno")
      expect(response.body).not_to include("Estudio Vidal")

      expect { post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Suyo" } } }
        .not_to change(SupportEvent, :count)
      expect(Block.find_by!(name: "Suyo").organization).to eq(other)
    end
  end

  describe "leaving" do
    it "records exit, clears the key and goes back to the organization's page" do
      enter_support

      expect { delete "/admin/panel/support" }.to change(SupportEvent, :count).by(1)

      expect(response).to redirect_to("/admin/organizations/#{organization.id}")
      expect(last_event).to have_attributes(action: "exit", organization: organization, admin: admin)
      expect(session[:support_organization_id]).to be_nil
      follow_redirect!
      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.support.exited", organization: "Estudio Vidal")))
      get "/admin/panel"
      expect(response).to redirect_to("/admin")
    end

    it "records exit when the admin signs out" do
      enter_support

      expect { delete "/admin/sign_out" }.to change(SupportEvent, :count).by(1)

      expect(last_event).to have_attributes(action: "exit", organization: organization)
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "ends when the organization no longer exists" do
      empty = create(:organization, name: "Efímera")
      enter_support(empty)
      empty.destroy!

      get "/admin/panel"

      expect(response).to redirect_to("/admin")
      expect(session[:support_organization_id]).to be_nil
    end

    it "only goes home for a coach" do
      sign_in_coach(coach)

      delete "/admin/panel/support"

      expect(response).to redirect_to("/admin/panel")
    end
  end

  describe "screens" do
    before { enter_support }

    it "renders every panel screen for the organization" do
      [
        "/admin/panel", "/admin/panel/clients", "/admin/panel/clients/new", "/admin/panel/clients/#{link.id}",
        "/admin/panel/settings", "/admin/panel/library/exercises", "/admin/panel/library/exercises?favorites=true",
        "/admin/panel/library/exercises/new", "/admin/panel/library/exercises/#{exercise.id}/edit",
        "/admin/panel/library/recipes", "/admin/panel/library/recipes/new",
        "/admin/panel/library/recipes/#{recipe.id}/edit", "/admin/panel/blocks", "/admin/panel/blocks/new",
        "/admin/panel/blocks/#{block.id}/edit", "/admin/panel/calendar", "/admin/panel/messages", "/admin/panel/ai",
        "/admin/panel/blocks/picker/exercises", "/admin/panel/blocks/picker/recipes",
        "/admin/panel/blocks/picker/blocks?parent_kind=training_week", "/admin/panel/library/recipes/picker/foods"
      ].each do |path|
        get path
        expect(response).to have_http_status(:ok), "expected GET #{path} to render, got #{response.status}"
      end
    end

    it "shows the admin as staff, no organization switcher and every client" do
      create(:membership, :owner, organization: other, user: coach)

      get "/admin/panel/clients"

      expect(response.body).to include("Sara Staff", I18n.t("backoffice.support.account_role"))
      expect(page.at_css("select[name=organization_id]")).to be_nil
      expect(page.css("a[href='/admin/panel/clients/#{link.id}']")).to be_present
    end

    it "hides the favorites (personal) in the library" do
      get "/admin/panel/library/exercises"

      expect(page.at_css("input[name=favorites]")).to be_nil
      expect(page.at_css("form[action='/admin/panel/library/exercises/#{exercise.id}/favorite']")).to be_nil
    end

    it "offers the organization's owners and coaches as the client's coach, the oldest owner first" do
      get "/admin/panel/clients/new"

      options = page.css("select[name='client[coach_id]'] option")
      expect(options.pluck("value")).to eq([ owner.id, coach.id ])
      expect(page.at_css("select[name='client[coach_id]'] option[selected]")["value"]).to eq(owner.id)
    end
  end

  describe "support bar" do
    def support_bar
      page.at_css(".support-bar[role=region]")
    end

    it "sits on top of every panel screen with the organization and the exit button" do
      enter_support

      [
        "/admin/panel", "/admin/panel/clients", "/admin/panel/clients/new", "/admin/panel/clients/#{link.id}",
        "/admin/panel/settings", "/admin/panel/library/exercises", "/admin/panel/library/exercises/new",
        "/admin/panel/library/recipes", "/admin/panel/library/recipes/#{recipe.id}/edit", "/admin/panel/blocks",
        "/admin/panel/blocks/new", "/admin/panel/blocks/#{block.id}/edit", "/admin/panel/calendar"
      ].each do |path|
        get path

        expect(support_bar).to be_present, "expected the support bar on GET #{path}"
        expect(page.at_css("body")["class"]).to include("support-mode")
        expect(support_bar.css("strong").map(&:text)).to all(eq("Estudio Vidal"))
        exit_form = support_bar.at_css("form[action='/admin/panel/support']")
        expect(exit_form.at_css("input[name=_method][value=delete]")).to be_present
        expect(exit_form.at_css("button").text).to include(I18n.t("backoffice.support.bar.exit"))
      end
    end

    it "says whose panel it is" do
      enter_support

      get "/admin/panel"

      expect(support_bar["aria-label"]).to eq(I18n.t("backoffice.support.bar.label"))
      expect(support_bar.text.squish).to include("Estás viendo el panel de Estudio Vidal como staff")
    end

    # Turbo keeps a permanent element while the next page has the same id:
    # a shared one would keep naming the previous organization.
    it "has an id of its own per organization, so Turbo never keeps another one's bar" do
      create(:membership, :owner, organization: other)
      enter_support
      get "/admin/panel"
      first_id = support_bar["id"]

      enter_support(other)
      get "/admin/panel"

      expect(first_id).to start_with("support-bar-#{organization.id}")
      expect(support_bar["id"]).to start_with("support-bar-#{other.id}")
    end

    it "is not there for a coach" do
      sign_in_coach(coach)

      get "/admin/panel"

      expect(response).to have_http_status(:ok)
      expect(support_bar).to be_nil
      expect(page.at_css("body")["class"].to_s).not_to include("support-mode")
    end

    it "is not there on staff screens, even with support mode open" do
      enter_support

      [ "/admin", "/admin/organizations", "/admin/organizations/#{organization.id}" ].each do |path|
        get path

        expect(response).to have_http_status(:ok)
        expect(support_bar).to be_nil, "expected no support bar on GET #{path}"
      end
    end
  end

  describe "owner powers, each write audited" do
    before { enter_support }

    it "creates a block with no author and records it" do
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Movilidad", status: "published" } }

      created = Block.find_by!(name: "Movilidad")
      expect(response).to redirect_to("/admin/panel/blocks/#{created.id}/edit")
      expect(created).to have_attributes(created_by_id: nil, status: "published", organization: organization)
      expect(last_event).to have_attributes(action: "create", resource_type: "Block", resource_id: created.id,
                                            detail: "blocks#create", admin: admin, organization: organization)
    end

    it "updates, duplicates and deletes a coach's block" do
      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Fuerza base 2", version: block.version } }
      expect(last_event).to have_attributes(action: "update", resource_type: "Block", resource_id: block.id,
                                            detail: "blocks#update")

      post "/admin/panel/blocks/#{block.id}/duplicate"
      copy = Block.where(copied_from_id: block.id).sole
      expect(copy.created_by_id).to be_nil
      expect(last_event).to have_attributes(action: "create", resource_id: copy.id, detail: "blocks#duplicate")

      expect { delete "/admin/panel/blocks/#{block.id}" }.to change(Block, :count).by(-1)
      expect(last_event).to have_attributes(action: "destroy", resource_type: "Block", resource_id: block.id)
    end

    it "creates an exercise and a recipe with no author" do
      post "/admin/panel/library/exercises", params: { exercise: { name: "Remo", type: "strength", status: "published" } }
      created = Exercise.find_by!(name: "Remo")
      expect(created).to have_attributes(created_by_id: nil, status: "published", organization: organization)
      expect(last_event).to have_attributes(action: "create", resource_type: "Exercise", resource_id: created.id,
                                            detail: "library_exercises#create")

      post "/admin/panel/library/recipes", params: { recipe: { name: "Tostada", base_servings: "1" } }
      created = Recipe.find_by!(name: "Tostada")
      expect(last_event).to have_attributes(action: "create", resource_type: "Recipe", resource_id: created.id)
    end

    it "records the library item on update and delete" do
      patch "/admin/panel/library/exercises/#{exercise.id}", params: { exercise: { name: "Plancha lateral" } }
      expect(last_event).to have_attributes(action: "update", resource_type: "Exercise", resource_id: exercise.id)

      delete "/admin/panel/library/recipes/#{recipe.id}"
      expect(last_event).to have_attributes(action: "destroy", resource_type: "Recipe", resource_id: recipe.id)
    end

    it "invites a client for the oldest owner by default, with no inviter" do
      post "/admin/panel/clients", params: { client: { email: "nueva@estudio.test" } }

      invited = CoachClient.find_by!(email: "nueva@estudio.test")
      expect(response).to redirect_to("/admin/panel/clients/#{invited.id}")
      expect(invited).to have_attributes(coach: owner, invited_by_id: nil, status: "invited")
      expect(last_event).to have_attributes(action: "create", resource_type: "CoachClient", resource_id: invited.id,
                                            detail: "clients#create")
    end

    it "invites a client for the chosen coach, never for an assistant" do
      assistant = create(:membership, :assistant, organization: organization).user

      post "/admin/panel/clients", params: { client: { email: "otra@estudio.test", coach_id: coach.id } }
      expect(CoachClient.find_by!(email: "otra@estudio.test").coach).to eq(coach)

      expect do
        post "/admin/panel/clients", params: { client: { email: "mas@estudio.test", coach_id: assistant.id } }
      end.not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "archives a client" do
      post "/admin/panel/clients/#{link.id}/archive"

      expect(link.reload).to be_archived
      expect(last_event).to have_attributes(action: "update", resource_type: "CoachClient", resource_id: link.id,
                                            detail: "clients#archive")
    end

    it "invites a member with no inviter and revokes the invitation" do
      post "/admin/panel/invitations", params: { invitation: { email: "nuevo@estudio.test", role: "coach" } }

      invitation = Invitation.find_by!(email: "nuevo@estudio.test")
      expect(invitation.invited_by_id).to be_nil
      expect(last_event).to have_attributes(action: "create", resource_type: "Invitation", resource_id: invitation.id)

      delete "/admin/panel/invitations/#{invitation.id}"
      expect(invitation.reload.status).to eq("revoked")
      expect(last_event).to have_attributes(action: "destroy", resource_type: "Invitation", resource_id: invitation.id)
    end

    it "changes a member's role and removes a member" do
      patch "/admin/panel/memberships/#{coach_membership.id}", params: { membership: { role: "assistant" } }

      expect(coach_membership.reload.role).to eq("assistant")
      expect(last_event).to have_attributes(action: "update", resource_type: "Membership",
                                            resource_id: coach_membership.id, detail: "memberships#update")

      delete "/admin/panel/memberships/#{coach_membership.id}"
      expect(Membership).not_to exist(coach_membership.id)
      expect(last_event).to have_attributes(action: "destroy", resource_id: coach_membership.id)
    end

    it "scales a block into a copy, recorded as its creation" do
      day = create(:block, :nutrition_day, organization: organization, name: "Día")
      create(:block_recipe, block: day, recipe: create(:recipe, kcal: 500), servings: 1, meal_type: "lunch", position: 0)

      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000", in_place: "0", version: day.version }

      copy = Block.where(copied_from_id: day.id).sole
      expect(last_event).to have_attributes(action: "create", resource_id: copy.id, detail: "blocks#scale")
    end

    it "doesn't record the live nutrition preview or a failed save" do
      expect do
        post "/admin/panel/blocks/nutrition_preview", params: { block: { kind: "meal", recipes: [] } }
        post "/admin/panel/blocks", params: { block: { kind: "training_week", name: "" } }
      end.not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "doesn't switch organization" do
      expect do
        patch "/admin/panel/organization", params: { organization_id: other.id }
      end.not_to change(SupportEvent, :count)

      expect(response).to redirect_to("/admin/panel")
      follow_redirect!
      expect(response.body).to include("Estudio Vidal")
    end

    it "refuses favorites (403), writing nothing" do
      expect do
        put "/admin/panel/library/exercises/#{exercise.id}/favorite"
        expect(response).to have_http_status(:forbidden)
        delete "/admin/panel/library/recipes/#{recipe.id}/favorite"
        expect(response).to have_http_status(:forbidden)
      end.not_to change { [ LibraryFavorite.count, SupportEvent.count ] }
    end
  end

  describe "other organizations" do
    let!(:foreign_link) { create(:coach_client, :active, organization: other) }
    let!(:foreign_block) { create(:block, organization: other) }
    let!(:foreign_exercise) { create(:exercise, :private_item, organization: other) }
    let!(:foreign_member) { create(:membership, organization: other) }

    before { enter_support }

    it "are a 404, change nothing and record nothing" do
      requests = [
        [ :get, "/admin/panel/clients/#{foreign_link.id}" ],
        [ :post, "/admin/panel/clients/#{foreign_link.id}/archive" ],
        [ :get, "/admin/panel/blocks/#{foreign_block.id}/edit" ],
        [ :patch, "/admin/panel/blocks/#{foreign_block.id}" ],
        [ :delete, "/admin/panel/blocks/#{foreign_block.id}" ],
        [ :get, "/admin/panel/library/exercises/#{foreign_exercise.id}/edit" ],
        [ :delete, "/admin/panel/library/exercises/#{foreign_exercise.id}" ],
        [ :patch, "/admin/panel/memberships/#{foreign_member.id}" ]
      ]

      expect do
        requests.each do |verb, path|
          public_send(verb, path, params: { membership: { role: "owner" }, block: { name: "x" } })
          expect(response).to have_http_status(:not_found), "expected #{verb.upcase} #{path} to be a 404"
        end
      end.not_to change { [ SupportEvent.count, Block.count, Exercise.count, foreign_link.reload.status ] }
      expect(foreign_member.reload.role).to eq("coach")
    end

    it "never list their clients" do
      get "/admin/panel/clients"

      expect(page.css("a[href='/admin/panel/clients/#{foreign_link.id}']")).to be_empty
    end
  end
end

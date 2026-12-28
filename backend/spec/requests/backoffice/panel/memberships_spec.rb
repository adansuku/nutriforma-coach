# frozen_string_literal: true

require "rails_helper"

# Owner actions on members from the coach panel «Ajustes» (NUTRI-073):
# change a role and remove a member, same rules as the API (ManageMembership).
RSpec.describe "Coach panel memberships", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:user, :coach, name: "Olga") }
  let!(:owner_membership) { create(:membership, :owner, organization: organization, user: owner) }
  let!(:member) do
    create(:membership, :assistant, organization: organization, user: create(:user, :coach, name: "Ana"))
  end

  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" } }

  describe "as the owner" do
    before { sign_in_coach(owner) }

    it "changes a role from the real form and goes back to settings" do
      post "/admin/panel/memberships/#{member.id}", params: { _method: "patch", membership: { role: "coach" } }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/settings")
      expect(member.reload.role).to eq("coach")
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.settings.flash.role_changed", name: "Ana", role: "Entrenador"))
    end

    it "replaces the member row with a Turbo Stream" do
      patch "/admin/panel/memberships/#{member.id}", params: { membership: { role: "owner" } }, headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(action="replace" target="membership_#{member.id}"), %(target="settings-flash"))
      expect(member.reload.role).to eq("owner")
    end

    it "refuses demoting the last owner with 422 and the reason on the row" do
      post "/admin/panel/memberships/#{owner_membership.id}", params: { _method: "patch", membership: { role: "coach" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("La organización debe tener al menos un propietario")
      expect(owner_membership.reload.role).to eq("owner")
    end

    it "refuses demoting the last owner over Turbo Stream with the row restored" do
      patch "/admin/panel/memberships/#{owner_membership.id}", params: { membership: { role: "assistant" } },
                                                               headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(%(target="membership_#{owner_membership.id}"),
                                       "La organización debe tener al menos un propietario",
                                       %(<option selected="selected" value="owner">))
      expect(owner_membership.reload.role).to eq("owner")
    end

    it "refuses an unknown role with 422" do
      patch "/admin/panel/memberships/#{member.id}", params: { membership: { role: "superuser" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(member.reload.role).to eq("assistant")
    end

    it "lets the owner hand over ownership and then shows the screen read-only" do
      owner_membership # the owner demotes themself once another owner exists
      member.update!(role: "owner")

      post "/admin/panel/memberships/#{owner_membership.id}", params: { _method: "patch", membership: { role: "coach" } },
                                                              headers: turbo_stream

      expect(response).to redirect_to("/admin/panel/settings")
      expect(owner_membership.reload.role).to eq("coach")
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.settings.read_only"))
    end

    it "removes a member from the real form" do
      post "/admin/panel/memberships/#{member.id}", params: { _method: "delete" }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/settings")
      expect(Membership.exists?(member.id)).to be(false)
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.settings.flash.removed", name: "Ana"))
    end

    it "removes the member row with a Turbo Stream" do
      delete "/admin/panel/memberships/#{member.id}", headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(action="remove" target="membership_#{member.id}"))
      expect(Membership.exists?(member.id)).to be(false)
    end

    it "refuses removing the last owner with 422" do
      delete "/admin/panel/memberships/#{owner_membership.id}"

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("La organización debe tener al menos un propietario")
      expect(Membership.exists?(owner_membership.id)).to be(true)
    end

    it "answers 404 for a membership of another organization" do
      foreign = create(:membership, :owner, organization: create(:organization))

      patch "/admin/panel/memberships/#{foreign.id}", params: { membership: { role: "assistant" } }
      expect(response).to have_http_status(:not_found)

      delete "/admin/panel/memberships/#{foreign.id}"
      expect(response).to have_http_status(:not_found)

      expect(foreign.reload.role).to eq("owner")
    end
  end

  %i[coach assistant].each do |role|
    it "renders the 403 page and changes nothing for a #{role}" do
      user = create(:user, :coach)
      create(:membership, role: role.to_s, organization: organization, user: user)
      sign_in_coach(user)

      post "/admin/panel/memberships/#{member.id}", params: { _method: "patch", membership: { role: "coach" } }
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))

      post "/admin/panel/memberships/#{owner_membership.id}", params: { _method: "delete" }
      expect(response).to have_http_status(:forbidden)

      expect(member.reload.role).to eq("assistant")
      expect(Membership.exists?(owner_membership.id)).to be(true)
    end
  end

  it "sends a signed-out visitor to the login" do
    patch "/admin/panel/memberships/#{member.id}", params: { membership: { role: "coach" } }

    expect(response).to redirect_to("/admin/sign_in")
    expect(member.reload.role).to eq("assistant")
  end
end

# frozen_string_literal: true

require "rails_helper"

# Member invitations from the coach panel «Ajustes» (NUTRI-073), owner only,
# same rules as the API (InviteMember, Invitation#revoke!).
RSpec.describe "Coach panel member invitations", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:user, :coach) }

  before { create(:membership, :owner, organization: organization, user: owner) }

  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" } }

  def copyable_values(scope)
    Nokogiri::HTML(response.body).css("#{scope} code").map { |code| code.text.strip }
  end

  describe "as the owner" do
    before { sign_in_coach(owner) }

    it "creates an invitation and shows its link on settings, also after a reload" do
      expect do
        post "/admin/panel/invitations", params: { invitation: { email: " Nueva@Club.test ", role: "assistant" } }
      end.to change(organization.invitations, :count).by(1)

      invitation = organization.invitations.last
      expect(invitation).to have_attributes(email: "nueva@club.test", role: "assistant", invited_by: owner)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/settings")

      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.settings.flash.invited", email: "nueva@club.test"),
                                       I18n.t("backoffice.panel.settings.link_hint", email: "nueva@club.test"))
      link = "http://www.example.com/admin/invitations/#{invitation.token}"
      expect(copyable_values("#created_invitation_#{invitation.id}")).to eq([ link ])

      get "/admin/panel/settings"
      expect(Nokogiri::HTML(response.body).at("#created_invitation_#{invitation.id}")).to be_nil
      expect(copyable_values("#invitation_#{invitation.id}")).to eq([ link ])
    end

    it "gives every pending invitation its own link with a named copy button, never saying token" do
      pending = %w[a@club.test b@club.test].map { |email| create(:invitation, organization: organization, email: email) }
      expired = create(:invitation, :expired, organization: organization)

      get "/admin/panel/settings"

      pending.each do |invitation|
        row = Nokogiri::HTML(response.body).at("#invitation_#{invitation.id}")
        expect(row.at("code").text).to end_with("/admin/invitations/#{invitation.token}")
        name = I18n.t("backoffice.panel.settings.invitation_link_of", email: invitation.email)
        expect(row.at("button[data-clipboard-target=button]")["aria-label"])
          .to eq(I18n.t("backoffice.panel.common.copy_named", name: name))
      end
      expect(response.body).not_to include(expired.token)
      expect(Nokogiri::HTML(response.body).at("main").text).not_to match(/token/i)
    end

    it "keeps the links of the remaining invitations after a Turbo Stream revoke" do
      gone = create(:invitation, organization: organization)
      kept = create(:invitation, organization: organization)

      delete "/admin/panel/invitations/#{gone.id}", headers: turbo_stream

      expect(response.body).to include("/admin/invitations/#{kept.token}")
      expect(response.body).not_to include(gone.token)
    end

    it "re-inviting the same email revokes the previous pending invitation" do
      previous = create(:invitation, organization: organization, email: "nueva@club.test")

      post "/admin/panel/invitations", params: { invitation: { email: "nueva@club.test", role: "coach" } }

      expect(response).to have_http_status(:see_other)
      expect(previous.reload.status).to eq("revoked")
    end

    it "shows an invalid email inline with 422 and keeps what was typed" do
      expect do
        post "/admin/panel/invitations", params: { invitation: { email: "not-an-email", role: "coach" } }
      end.not_to change(Invitation, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("El email no es válido", %(value="not-an-email"))
    end

    it "refuses the owner role (only coach or assistant) with 422" do
      post "/admin/panel/invitations", params: { invitation: { email: "x@club.test", role: "owner" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(Invitation.count).to eq(0)
    end

    it "refuses inviting an existing member with 422" do
      member = create(:membership, organization: organization, user: create(:user, :coach, email: "ya@club.test"))

      post "/admin/panel/invitations", params: { invitation: { email: member.user.email, role: "coach" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("ya pertenece a un miembro de la organización")
    end

    it "revokes a pending invitation from the real form" do
      invitation = create(:invitation, organization: organization, email: "nueva@club.test")

      post "/admin/panel/invitations/#{invitation.id}", params: { _method: "delete" }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/settings")
      expect(invitation.reload.status).to eq("revoked")
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.settings.flash.revoked", email: "nueva@club.test"),
                                       I18n.t("backoffice.panel.settings.invitations_empty"))
    end

    it "revokes with a Turbo Stream that refreshes the invitations list" do
      invitation = create(:invitation, organization: organization)

      delete "/admin/panel/invitations/#{invitation.id}", headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(action="replace" target="member-invitations"),
                                       I18n.t("backoffice.panel.settings.invitations_empty"))
      expect(invitation.reload.status).to eq("revoked")
    end

    it "answers 422 for an invitation that is no longer pending" do
      invitation = create(:invitation, :expired, organization: organization)

      delete "/admin/panel/invitations/#{invitation.id}"

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("La invitación ha caducado")
      expect(invitation.reload.revoked_at).to be_nil
    end

    it "answers 404 for an invitation of another organization" do
      foreign = create(:invitation, organization: create(:organization))

      delete "/admin/panel/invitations/#{foreign.id}"

      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.status).to eq("pending")
    end
  end

  it "shows the owner of one organization no links of another where they are only a coach" do
    other = create(:organization, name: "Otro Club")
    create(:membership, :owner, organization: other)
    create(:membership, organization: other, role: "coach", user: owner)
    foreign = create(:invitation, organization: other)
    own = create(:invitation, organization: organization)
    sign_in_coach(owner)

    get "/admin/panel/settings"
    expect(response.body).to include(own.token)
    expect(response.body).not_to include(foreign.token)

    patch "/admin/panel/organization", params: { organization_id: other.id }
    get "/admin/panel/settings"
    expect(response.body).not_to include(foreign.token, own.token, "/admin/invitations/")
  end

  it "shows the links to staff in support mode, who act as the owner" do
    invitation = create(:invitation, organization: organization)
    sign_in create(:admin), scope: :admin
    post "/admin/organizations/#{organization.id}/support"

    get "/admin/panel/settings"

    expect(copyable_values("#invitation_#{invitation.id}").sole).to end_with("/admin/invitations/#{invitation.token}")
  end

  it "shows no links to anonymous visitors" do
    create(:invitation, organization: organization)

    get "/admin/panel/settings"

    expect(response).to redirect_to("/admin/sign_in")
  end

  %i[coach assistant].each do |role|
    it "renders the 403 page and changes nothing for a #{role}" do
      user = create(:user, :coach)
      create(:membership, role: role.to_s, organization: organization, user: user)
      invitation = create(:invitation, organization: organization)
      sign_in_coach(user)

      expect do
        post "/admin/panel/invitations", params: { invitation: { email: "nueva@club.test", role: "coach" } }
      end.not_to change(Invitation, :count)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))

      post "/admin/panel/invitations/#{invitation.id}", params: { _method: "delete" }
      expect(response).to have_http_status(:forbidden)
      expect(invitation.reload.status).to eq("pending")
    end
  end
end

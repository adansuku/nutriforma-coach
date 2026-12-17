# frozen_string_literal: true

require "rails_helper"

# Coach panel «Ajustes» screen (NUTRI-073): the organization's team for every
# member, the management forms for the owner only.
RSpec.describe "Coach panel settings", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:user, :coach, name: "Olga Dueña", email: "olga@club.test") }
  let!(:owner_membership) { create(:membership, :owner, organization: organization, user: owner, created_at: 3.days.ago) }
  let!(:coach_membership) do
    create(:membership, organization: organization, created_at: 2.days.ago,
                        user: create(:user, :coach, name: "Carlos Coach", email: "carlos@club.test"))
  end
  let!(:assistant_membership) do
    create(:membership, :assistant, organization: organization, created_at: 1.day.ago,
                                    user: create(:user, :coach, name: "", email: "asis@club.test"))
  end
  let!(:pending_invitation) { create(:invitation, organization: organization, email: "nueva@club.test", role: "coach") }

  def page
    Nokogiri::HTML(response.body)
  end

  describe "as the owner" do
    before { sign_in_coach(owner) }

    it "lists the organization, the members and the owner's role" do
      get "/admin/panel/settings"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Club Norte", "Olga Dueña (tú)", "Carlos Coach", "carlos@club.test",
                                       "asis@club.test", I18n.t("backoffice.panel.settings.unnamed"))
      expect(page.css("#settings-members li").size).to eq(3)
    end

    it "renders a role select per member, remove buttons for the others and the invitation forms" do
      get "/admin/panel/settings"

      expect(page.css("select[name='membership[role]']").size).to eq(3)
      remove_forms = page.css("form[action^='/admin/panel/memberships/'] input[name='_method'][value='delete']")
      expect(remove_forms.size).to eq(2) # never the owner's own membership
      expect(page.at_css("form[action='/admin/panel/invitations']")).to be_present
      expect(response.body).to include("nueva@club.test", I18n.t("backoffice.panel.settings.revoke"))
      expect(response.body).not_to include(I18n.t("backoffice.panel.settings.read_only"))
    end

    it "shows the empty state when there are no pending invitations" do
      pending_invitation.revoke!
      create(:invitation, :expired, organization: organization, email: "old@club.test")

      get "/admin/panel/settings"

      expect(response.body).to include(I18n.t("backoffice.panel.settings.invitations_empty"))
      expect(response.body).not_to include("old@club.test")
    end

    it "does not list invitations or members of another organization" do
      other = create(:organization, name: "Otro Club")
      create(:membership, organization: other, user: create(:user, :coach, email: "ajeno@otro.test"))
      create(:invitation, organization: other, email: "invitado@otro.test")

      get "/admin/panel/settings"

      expect(response.body).not_to include("ajeno@otro.test", "invitado@otro.test")
    end
  end

  %i[coach assistant].each do |role|
    describe "as a #{role}" do
      before { sign_in_coach(public_send(:"#{role}_membership").user) }

      it "shows the team read-only, without any form or the invitations" do
        get "/admin/panel/settings"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Club Norte", "Olga Dueña", "carlos@club.test",
                                         I18n.t("backoffice.panel.settings.read_only"))
        expect(page.css("#backoffice-main form")).to be_empty
        expect(page.css("select[name='membership[role]']")).to be_empty
        expect(response.body).not_to include("nueva@club.test", I18n.t("backoffice.panel.settings.invite_title"))
        expect(response.body).not_to include(pending_invitation.token, "/admin/invitations/")
      end
    end
  end

  # NUTRI-104: same two initials as the rest of the panel, and a refused
  # invite whose message is brought into view.
  describe "polish" do
    before { sign_in_coach(owner) }

    it "draws member and organization avatars with two initials" do
      get "/admin/panel/settings"

      expect(page.at_css("##{ActionView::RecordIdentifier.dom_id(owner_membership)} span[aria-hidden]").text).to eq("OD")
      expect(page.at_css("[aria-labelledby=settings-organization-title] span[aria-hidden]").text).to eq("CN")
    end

    it "focuses the error when the invited email is already a member" do
      post "/admin/panel/invitations", params: { invitation: { email: owner.email, role: "coach" } }

      expect(response).to have_http_status(:unprocessable_content)
      error = page.at_css("#invite-error")
      expect(error.text).to be_present
      expect(error["role"]).to eq("alert")
      expect(error["tabindex"]).to eq("-1")
      expect(error.key?("autofocus")).to be(true)
      expect(error["data-controller"]).to eq("reveal-error")
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice organizations", type: :request do
  let(:organization) { create(:organization, name: "Club Atlético Norte") }
  let!(:owner) { create(:membership, :owner, organization: organization, user: create(:user, :coach, name: "Laura", email: "laura@test.com")) }
  let!(:assistant) { create(:membership, :assistant, organization: organization, user: create(:user, :coach, name: "Pablo")) }

  it "requires a signed-in admin" do
    get "/admin/organizations"

    expect(response).to redirect_to(new_admin_session_path)
  end

  context "when signed in as staff" do
    before { sign_in create(:admin, role: "operator"), scope: :admin }

    describe "GET /admin/organizations" do
      it "lists organizations with member count and owner email" do
        create(:organization, name: "Estudio Sur")

        get "/admin/organizations"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Club Atlético Norte", "Estudio Sur", "laura@test.com")
        row = response.body[/Club Atlético Norte.*?<\/tr>/m]
        expect(row).to include(">2<")
      end

      it "searches by name ignoring case and accents" do
        create(:organization, name: "Estudio Sur")

        get "/admin/organizations", params: { q: "atletico" }

        expect(response.body).to include("Club Atlético Norte")
        expect(response.body).not_to include("Estudio Sur")
      end

      it "shows an empty state when nothing matches" do
        get "/admin/organizations", params: { q: "zzz" }

        expect(response.body).to include("Ninguna organización coincide con «zzz»")
      end

      it "has an entry in the navigation rail" do
        get "/admin/organizations"

        expect(response.body).to include('aria-current="page"', "Organizaciones")
      end
    end

    describe "GET /admin/organizations/:id" do
      it "shows members with role and link to the user, and pending invitations only" do
        create(:invitation, organization: organization, email: "pending@test.com", role: "coach")
        create(:invitation, :revoked, organization: organization, email: "revoked@test.com")

        get "/admin/organizations/#{organization.id}"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Laura", "Pablo", "Propietario", "Asistente")
        expect(response.body).to include("/admin/users/#{owner.user_id}")
        expect(response.body).to include("pending@test.com")
        expect(response.body).not_to include("revoked@test.com")
      end

      it "never shows invitation tokens to staff" do
        invitation = create(:invitation, organization: organization)

        get "/admin/organizations/#{organization.id}"

        expect(response.body).not_to include(invitation.token)
      end

      it "returns 404 for an unknown organization" do
        get "/admin/organizations/#{SecureRandom.uuid}"

        expect(response).to have_http_status(:not_found)
      end
    end

    describe "GET /admin/users/:id" do
      it "shows the account role and the organizations linking to each" do
        get "/admin/users/#{owner.user_id}"

        expect(response.body).to include("Entrenador", "Club Atlético Norte", "/admin/organizations/#{organization.id}")
      end

      it "shows an empty state for an athlete" do
        get "/admin/users/#{create(:user).id}"

        expect(response.body).to include("Atleta", "No pertenece a ninguna organización.")
      end
    end
  end
end

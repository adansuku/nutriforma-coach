# frozen_string_literal: true

require "rails_helper"

# Permission matrix at the API level (NUTRI-043): every role against every
# implemented organization action. A non-member (athlete or a coach of
# another organization) gets 404 (scope first); a member without
# permission gets 403. The full matrix (incl. future actions) is covered
# cell by cell in spec/domain/organizations/permission_matrix_spec.rb.
RSpec.describe "Organization permission matrix", type: :request do
  let(:organization) { create(:organization) }
  let!(:owner_membership) { create(:membership, :owner, organization: organization) }
  let!(:target) { create(:membership, :assistant, organization: organization) }
  let!(:invitation) { create(:invitation, organization: organization) }

  let(:actors) do
    {
      owner: owner_membership.user,
      coach: create(:membership, organization: organization, role: "coach").user,
      assistant: create(:membership, :assistant, organization: organization).user,
      athlete: create(:user),
      other_org_owner: create(:membership, :owner).user
    }
  end

  base = "/v1/organizations"
  actions = {
    "GET organization" => ->(o, _t, _i) { [ :get, "#{base}/#{o.id}", nil ] },
    "PATCH organization" => ->(o, _t, _i) { [ :patch, "#{base}/#{o.id}", { organization: { name: "Renamed" } } ] },
    "GET memberships" => ->(o, _t, _i) { [ :get, "#{base}/#{o.id}/memberships", nil ] },
    "PATCH membership" => ->(o, t, _i) { [ :patch, "#{base}/#{o.id}/memberships/#{t.id}", { membership: { role: "coach" } } ] },
    "DELETE membership" => ->(o, t, _i) { [ :delete, "#{base}/#{o.id}/memberships/#{t.id}", nil ] },
    "GET invitations" => ->(o, _t, _i) { [ :get, "#{base}/#{o.id}/invitations", nil ] },
    "POST invitation" => ->(o, _t, _i) { [ :post, "#{base}/#{o.id}/invitations", { invitation: { email: "x@test.com", role: "coach" } } ] },
    "DELETE invitation" => ->(o, _t, i) { [ :delete, "#{base}/#{o.id}/invitations/#{i.id}", nil ] }
  }

  expected = {
    "GET organization" => { owner: 200, coach: 200, assistant: 200, athlete: 404, other_org_owner: 404 },
    "PATCH organization" => { owner: 200, coach: 403, assistant: 403, athlete: 404, other_org_owner: 404 },
    "GET memberships" => { owner: 200, coach: 200, assistant: 200, athlete: 404, other_org_owner: 404 },
    "PATCH membership" => { owner: 200, coach: 403, assistant: 403, athlete: 404, other_org_owner: 404 },
    "DELETE membership" => { owner: 204, coach: 403, assistant: 403, athlete: 404, other_org_owner: 404 },
    "GET invitations" => { owner: 200, coach: 403, assistant: 403, athlete: 404, other_org_owner: 404 },
    "POST invitation" => { owner: 201, coach: 403, assistant: 403, athlete: 404, other_org_owner: 404 },
    "DELETE invitation" => { owner: 204, coach: 403, assistant: 403, athlete: 404, other_org_owner: 404 }
  }

  expected.each do |action, by_role|
    describe action do
      by_role.each do |role, status|
        it "returns #{status} for #{role}" do
          verb, path, body = actions.fetch(action).call(organization, target, invitation)

          public_send(verb, path, params: body, headers: auth_header_for(actors.fetch(role)), as: :json)

          expect(response).to have_http_status(status)
          expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_authorized")) if status == 403
          expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_found")) if status == 404
        end
      end
    end
  end

  # A denied write must be a no-op, not just a 403/404: nothing in the
  # organization, its members or its invitations may change.
  describe "denied writes leave the database unchanged" do
    def snapshot
      {
        organization_name: organization.reload.name,
        memberships: organization.memberships.order(:id).pluck(:id, :user_id, :role),
        invitations: Invitation.order(:id).pluck(:id, :email, :role, :revoked_at, :accepted_at),
        invitation_count: Invitation.count
      }
    end

    write_actions = expected.keys.reject { |action| action.start_with?("GET") }

    write_actions.each do |action|
      expected.fetch(action).each do |role, status|
        next if status < 400

        it "#{action} as #{role} (#{status}) changes nothing" do
          verb, path, body = actions.fetch(action).call(organization, target, invitation)
          headers = auth_header_for(actors.fetch(role))
          before = snapshot

          public_send(verb, path, params: body, headers: headers, as: :json)

          expect(response).to have_http_status(status)
          expect(snapshot).to eq(before)
        end
      end
    end

    it "an unauthenticated write changes nothing" do
      before = snapshot

      write_actions.each do |action|
        verb, path, body = actions.fetch(action).call(organization, target, invitation)
        public_send(verb, path, params: body, as: :json)
      end

      expect(snapshot).to eq(before)
    end
  end

  describe "a user with different roles in two organizations" do
    let(:owner_here) { owner_membership.user }
    let(:other_org) { create(:organization) }
    let!(:other_owner) { create(:membership, :owner, organization: other_org) }
    let!(:other_target) { create(:membership, :assistant, organization: other_org) }

    before { create(:membership, :assistant, organization: other_org, user: owner_here) }

    it "gets the permissions of their role in the requested organization, not their highest one" do
      patch "#{base}/#{other_org.id}/memberships/#{other_target.id}",
            params: { membership: { role: "coach" } }, headers: auth_header_for(owner_here), as: :json

      expect(response).to have_http_status(:forbidden)
      expect(other_target.reload.role).to eq("assistant")
    end

    it "cannot invite into the organization where they are only an assistant" do
      expect do
        post "#{base}/#{other_org.id}/invitations",
             params: { invitation: { email: "x@test.com", role: "coach" } }, headers: auth_header_for(owner_here), as: :json
      end.not_to change(Invitation, :count)

      expect(response).to have_http_status(:forbidden)
    end

    it "still manages the organization they own" do
      patch "#{base}/#{organization.id}/memberships/#{target.id}",
            params: { membership: { role: "coach" } }, headers: auth_header_for(owner_here), as: :json

      expect(response).to have_http_status(:ok)
      expect(target.reload.role).to eq("coach")
    end
  end

  it "requires authentication on every organization endpoint" do
    actions.each_value do |build|
      verb, path, body = build.call(organization, target, invitation)
      public_send(verb, path, params: body, as: :json)

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "cross-organization ids" do
    let(:owner) { owner_membership.user }
    let(:other_org) { create(:organization) }
    let!(:foreign_membership) { create(:membership, organization: other_org, role: "coach") }
    let!(:foreign_invitation) { create(:invitation, organization: other_org) }

    it "returns 404 for another organization" do
      get "/v1/organizations/#{other_org.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 for a membership of another organization through my organization" do
      patch "/v1/organizations/#{organization.id}/memberships/#{foreign_membership.id}",
            params: { membership: { role: "assistant" } }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:not_found)
      expect(foreign_membership.reload.role).to eq("coach")
    end

    it "returns 404 when removing a membership of another organization" do
      delete "/v1/organizations/#{organization.id}/memberships/#{foreign_membership.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:not_found)
      expect(Membership.exists?(foreign_membership.id)).to be(true)
    end

    it "returns 404 for an invitation of another organization through my organization" do
      delete "/v1/organizations/#{organization.id}/invitations/#{foreign_invitation.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:not_found)
      expect(foreign_invitation.reload.status).to eq("pending")
    end

    it "returns 404 for a malformed id" do
      get "/v1/organizations/not-a-uuid", headers: auth_header_for(owner)

      expect(response).to have_http_status(:not_found)
    end
  end
end

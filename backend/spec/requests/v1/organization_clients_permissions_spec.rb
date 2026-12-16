# frozen_string_literal: true

require "rails_helper"

# Every role against every client endpoint (NUTRI-044). The target is an
# active client of `coach`, assigned to `assistant`. Out of the user's reach
# (non-member, other org, another coach's client, an unassigned assistant)
# → 404 (scope first); in reach but without permission → 403.
RSpec.describe "Organization clients permissions", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:other_coach) { create(:membership, organization: organization, role: "coach").user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:spare_assistant) { create(:membership, :assistant, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }

  let(:actors) do
    {
      owner: owner,
      coach: coach,
      other_coach: other_coach,
      assistant: assistant,
      unassigned_assistant: spare_assistant,
      athlete: create(:user),
      other_org_owner: create(:membership, :owner).user
    }
  end

  before do
    create(:coach_client_assistant, coach_client: link, assistant: assistant)
    actors
  end

  base = ->(o) { "/v1/organizations/#{o.id}/clients" }
  actions = {
    "GET clients" => ->(o, _l, _c) { [ :get, base.(o), nil ] },
    "POST client" => ->(o, _l, _c) { [ :post, base.(o), { email: "new@test.com" } ] },
    "POST client for coach" => ->(o, _l, c) { [ :post, base.(o), { coach_id: c[:coach].id } ] },
    "GET client" => ->(o, l, _c) { [ :get, "#{base.(o)}/#{l.id}", nil ] },
    "PATCH engine_plans" => ->(o, l, _c) { [ :patch, "#{base.(o)}/#{l.id}", { engine_plans: true } ] },
    "PATCH coach_id" => ->(o, l, c) { [ :patch, "#{base.(o)}/#{l.id}", { coach_id: c[:other_coach].id } ] },
    "POST archive" => ->(o, l, _c) { [ :post, "#{base.(o)}/#{l.id}/archive", nil ] },
    "PUT assistant" => ->(o, l, c) { [ :put, "#{base.(o)}/#{l.id}/assistants/#{c[:unassigned_assistant].id}", nil ] },
    "DELETE assistant" => ->(o, l, c) { [ :delete, "#{base.(o)}/#{l.id}/assistants/#{c[:assistant].id}", nil ] }
  }

  # owner, coach, other_coach, assistant, unassigned_assistant, athlete, other_org_owner
  roles = %i[owner coach other_coach assistant unassigned_assistant athlete other_org_owner]
  expected = {
    "GET clients" =>           [ 200, 200, 200, 200, 200, 404, 404 ],
    "POST client" =>           [ 201, 201, 201, 403, 403, 404, 404 ],
    "POST client for coach" => [ 201, 201, 403, 403, 403, 404, 404 ],
    "GET client" =>            [ 200, 200, 404, 200, 404, 404, 404 ],
    "PATCH engine_plans" =>    [ 200, 200, 404, 403, 404, 404, 404 ],
    "PATCH coach_id" =>        [ 200, 403, 404, 403, 404, 404, 404 ],
    "POST archive" =>          [ 200, 200, 404, 403, 404, 404, 404 ],
    "PUT assistant" =>         [ 200, 200, 404, 403, 404, 404, 404 ],
    "DELETE assistant" =>      [ 200, 200, 404, 403, 404, 404, 404 ]
  }.transform_values { |statuses| roles.zip(statuses).to_h }

  def perform(action_proc, role)
    verb, path, body = action_proc.call(organization, link, actors)
    public_send(verb, path, params: body, headers: auth_header_for(actors.fetch(role)), as: :json)
  end

  expected.each do |action, by_role|
    describe action do
      by_role.each do |role, status|
        it "returns #{status} for #{role}" do
          perform(actions.fetch(action), role)

          expect(response).to have_http_status(status)
          expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_authorized")) if status == 403
          expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_found")) if status == 404
        end
      end
    end
  end

  # A denied write must be a no-op, not just a 403/404.
  describe "denied writes leave the database unchanged" do
    def snapshot
      {
        links: CoachClient.order(:id).pluck(:id, :coach_id, :status, :engine_plans, :archived_at),
        assistants: CoachClientAssistant.order(:id).pluck(:coach_client_id, :assistant_id)
      }
    end

    expected.reject { |action, _| action.start_with?("GET") }.each do |action, by_role|
      by_role.select { |_role, status| [ 403, 404 ].include?(status) }.each_key do |role|
        it "#{action} by #{role}" do
          before = snapshot

          perform(actions.fetch(action), role)

          expect(snapshot).to eq(before)
        end
      end
    end
  end
end

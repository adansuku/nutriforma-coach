# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: every role against every calendar endpoint. The target is an
# active client of `coach`, assigned to `assistant`. Out of the user's reach
# (non-member, other org, another coach's client, an unassigned assistant)
# → 404 (scope first); in reach but without permission → 403. Reads need
# view_clients, writes assign_plans (an assistant only reads).
RSpec.describe "Client calendar permissions", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:other_coach) { create(:membership, organization: organization, role: "coach").user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:spare_assistant) { create(:membership, :assistant, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:monday) { Date.new(2027, 1, 4) }
  let(:plan) { create(:training_plan, user: link.client, starts_on: monday) }
  let(:session) { create(:session, training_plan: plan, day: 1) }
  let(:meal) { create(:meal, nutrition_plan: create(:nutrition_plan, user: link.client, starts_on: monday)) }
  let(:block) { create(:block, organization: organization).tap { |b| create(:block_exercise, block: b) } }
  let(:operation) do
    CalendarOperation.create!(organization: organization, client: link.client, kind: "apply", block: block,
                              payload: { "options" => { "starts_on" => "2027-01-11", "mode" => "replace" } })
  end

  let(:actors) do
    { owner: owner, coach: coach, other_coach: other_coach, assistant: assistant, unassigned_assistant: spare_assistant,
      athlete: link.client, other_org_owner: create(:membership, :owner).user }
  end

  before do
    create(:coach_client_assistant, coach_client: link, assistant: assistant)
    actors
  end

  actions = {
    "GET calendar" => ->(c) { [ :get, "", nil ] },
    "GET operations" => ->(c) { [ :get, "/operations", nil ] },
    "POST apply" => ->(c) { [ :post, "/apply", { block_id: c.block.id, starts_on: "2027-01-11", dry_run: true } ] },
    "POST copy" => ->(c) { [ :post, "/copy", { from: "2027-01-04", to: "2027-01-04", targets: [ "2027-01-05" ] } ] },
    "POST move" => ->(c) { [ :post, "/move", { type: "session", id: c.session.id, to_date: "2027-01-06" } ] },
    "POST engine-draft" => ->(_c) { [ :post, "/engine-draft", { starts_on: "2027-01-04", dry_run: true } ] },
    "POST undo" => ->(c) { c.operation && [ :post, "/undo", nil ] },
    "POST reapply" => ->(c) { [ :post, "/operations/#{c.operation.id}/reapply", nil ] },
    "PATCH session" => ->(c) { [ :patch, "/sessions/#{c.session.id}", { name: "x" } ] },
    "PUT exercises" => ->(c) { [ :put, "/sessions/#{c.session.id}/exercises", { exercises: [] } ] },
    "DELETE session" => ->(c) { [ :delete, "/sessions/#{c.session.id}", nil ] },
    "PATCH meal" => ->(c) { [ :patch, "/meals/#{c.meal.id}", { notes: "x" } ] },
    "DELETE meal" => ->(c) { [ :delete, "/meals/#{c.meal.id}", nil ] }
  }

  roles = %i[owner coach other_coach assistant unassigned_assistant athlete other_org_owner]
  read = [ 200, 200, 404, 200, 404, 404, 404 ]
  expected = {
    "GET calendar" => read,
    "GET operations" => read,
    "POST apply" => [ 200, 200, 404, 403, 404, 404, 404 ],
    "POST copy" => [ 201, 201, 404, 403, 404, 404, 404 ],
    "POST move" => [ 201, 201, 404, 403, 404, 404, 404 ],
    "POST engine-draft" => [ 422, 422, 404, 403, 404, 404, 404 ], # 422: the client has no profile
    "POST undo" => [ 200, 200, 404, 403, 404, 404, 404 ],
    "POST reapply" => [ 201, 201, 404, 403, 404, 404, 404 ],
    "PATCH session" => [ 200, 200, 404, 403, 404, 404, 404 ],
    "PUT exercises" => [ 200, 200, 404, 403, 404, 404, 404 ],
    "DELETE session" => [ 204, 204, 404, 403, 404, 404, 404 ],
    "PATCH meal" => [ 200, 200, 404, 403, 404, 404, 404 ],
    "DELETE meal" => [ 204, 204, 404, 403, 404, 404, 404 ]
  }.transform_values { |statuses| roles.zip(statuses).to_h }

  def perform(action_proc, role)
    create(:session, training_plan: plan, day: 1)
    verb, path, body = action_proc.call(self)
    url = "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar#{path}"
    public_send(verb, url, params: body, headers: auth_header_for(actors.fetch(role)), as: :json)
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

  describe "without a token" do
    actions.each do |action, action_proc|
      it "#{action} returns 401 and touches nothing" do
        create(:session, training_plan: plan, day: 1)
        verb, path, body = action_proc.call(self)
        before = [ plan_rows(link.client), CalendarOperation.count ]

        public_send(verb, "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar#{path}",
                    params: body, as: :json)

        expect(response).to have_http_status(:unauthorized)
        expect([ plan_rows(link.client), CalendarOperation.count ]).to eq(before)
      end
    end
  end

  describe "on an archived link" do
    actions.each do |action, action_proc|
      it "#{action} answers 422 client_not_active to its coach" do
        create(:session, training_plan: plan, day: 1)
        verb, path, body = action_proc.call(self)
        link.update!(status: "archived", archived_at: Time.current)

        public_send(verb, "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar#{path}",
                    params: body, headers: auth_header_for(coach), as: :json)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["code"]).to eq("client_not_active")
      end
    end
  end

  it "404s a client of another organization through this organization's URL" do
    foreign = create(:coach_client, :active)

    get "/v1/organizations/#{organization.id}/clients/#{foreign.id}/calendar", headers: auth_header_for(owner)

    expect(response).to have_http_status(:not_found)
  end

  it "answers 422 client_not_active to writes on an archived link" do
    link.update!(status: "archived", archived_at: Time.current)

    post "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar/undo", headers: auth_header_for(coach)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["code"]).to eq("client_not_active")
  end
end

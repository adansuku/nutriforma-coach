# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: the edges of the blocks API that complement
# spec/requests/v1/blocks_spec.rb — reach on every member route, users who
# are not members (athletes and clients included), fields the body can't
# set, references out of reach on update, order through the API and the
# cost of the list.
RSpec.describe "V1::Blocks boundaries", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:path) { "/v1/organizations/#{organization.id}/blocks" }
  let(:squat) { create(:exercise, name: "Sentadilla") }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def json
    response.parsed_body
  end

  def call_route(user, route, block)
    headers = auth_header_for(user)
    case route
    when :show then get "#{path}/#{block.id}", headers: headers
    when :update then patch "#{path}/#{block.id}", params: { name: "X" }, headers: headers, as: :json
    when :destroy then delete "#{path}/#{block.id}", headers: headers
    when :duplicate then post "#{path}/#{block.id}/duplicate", headers: headers
    when :schedule then get "#{path}/#{block.id}/schedule", headers: headers
    end
    response
  end

  member_routes = %i[show update destroy duplicate schedule]

  describe "another organization's block" do
    let(:foreign) { create(:block, :week, :published, name: "Ajeno") }

    member_routes.each do |route|
      it "is 404 on #{route} for the owner, leaving it untouched" do
        foreign
        expect { call_route(owner, route, foreign) }.not_to change(Block, :count)

        expect(response).to have_http_status(:not_found)
        expect(json["error"]).to eq(I18n.t("errors.not_found"))
        expect(foreign.reload).to have_attributes(name: "Ajeno", version: 1)
      end
    end

    it "is 404 through the other organization's URL for a non-member, even its own block id" do
      other_org = foreign.organization

      get "/v1/organizations/#{other_org.id}/blocks/#{foreign.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "users who are not members of the organization" do
    let(:block) { create(:block, organization: organization, created_by: coach) }
    # An athlete account (default role) and an active client of the
    # organization: athletes have no library cell, clients aren't members.
    let(:athlete) { create(:user) }
    let(:client) { create(:coach_client, :active, organization: organization, coach: coach).client }

    %i[athlete client].each do |who|
      member_routes.each do |route|
        it "#{who}: #{route} → 404" do
          expect(call_route(public_send(who), route, block).status).to eq(404)
          expect(block.reload).to have_attributes(name: block.name, version: 1)
        end
      end

      it "#{who}: index, create and from_session → 404" do
        headers = auth_header_for(public_send(who))

        get path, headers: headers
        expect(response).to have_http_status(:not_found)
        post path, params: { kind: "training_session", name: "N" }, headers: headers, as: :json
        expect(response).to have_http_status(:not_found)
        post "#{path}/from_session", params: { session_id: create(:session).id, name: "N" }, headers: headers, as: :json
        expect(response).to have_http_status(:not_found)
        expect(Block.where(name: "N")).to be_empty
      end
    end
  end

  describe "publish and delete cells" do
    it "an assistant can't publish their own draft, delete it or unpublish anything" do
      own_draft = create(:block, organization: organization, created_by: assistant)
      published = create(:block, :published, organization: organization, created_by: assistant)
      headers = auth_header_for(assistant)

      patch "#{path}/#{own_draft.id}", params: { status: "published" }, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)
      expect(json["error"]).to eq(I18n.t("errors.not_authorized"))
      delete "#{path}/#{own_draft.id}", headers: headers
      expect(response).to have_http_status(:forbidden)
      patch "#{path}/#{published.id}", params: { status: "draft" }, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      expect(own_draft.reload).to have_attributes(status: "draft", version: 1)
      expect(published.reload.status).to eq("published")
    end

    it "an assistant may edit a draft keeping it a draft (status sent as draft)" do
      draft = create(:block, organization: organization, created_by: coach)

      patch "#{path}/#{draft.id}", params: { status: "draft", name: "Borrador" }, headers: auth_header_for(assistant),
                                   as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include("status" => "draft", "name" => "Borrador", "version" => 2)
    end

    it "a coach can't unpublish or delete another coach's published block, but the owner can" do
      published = create(:block, :published, organization: organization, created_by: coach)

      patch "#{path}/#{published.id}", params: { status: "draft" }, headers: auth_header_for(other_coach), as: :json
      expect(response).to have_http_status(:forbidden)
      delete "#{path}/#{published.id}", headers: auth_header_for(other_coach)
      expect(response).to have_http_status(:forbidden)
      expect(published.reload.status).to eq("published")

      patch "#{path}/#{published.id}", params: { status: "draft" }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:ok)
      delete "#{path}/#{published.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:no_content)
    end

    it "only the owner deletes a block whose creator is gone" do
      orphan = create(:block, organization: organization, created_by: nil)

      delete "#{path}/#{orphan.id}", headers: auth_header_for(coach)
      expect(response).to have_http_status(:forbidden)
      delete "#{path}/#{orphan.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe "fields the body can't set" do
    let(:foreign_org) { create(:organization) }
    let(:forged) do
      { organization_id: foreign_org.id, created_by_id: owner.id, version: 42, source: "ai",
        copied_from_id: SecureRandom.uuid, source_session_id: SecureRandom.uuid, id: SecureRandom.uuid }
    end

    it "ignores them on create, flat or wrapped" do
      post path, params: { kind: "training_session", name: "Flat" }.merge(forged), headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:created)
      flat = json
      post path, params: { block: { kind: "training_session", name: "Wrapped" }.merge(forged) },
                 headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:created)

      [ flat, json ].each do |body|
        expect(body).to include("organization_id" => organization.id, "created_by_id" => coach.id, "version" => 1,
                                "source" => "manual", "copied_from_id" => nil, "source_session_id" => nil)
        expect(body["id"]).not_to eq(forged[:id])
      end
      expect(Block.where(organization: foreign_org)).to be_empty
    end

    it "ignores them on update (version only acts as the optimistic lock)" do
      block = create(:block, organization: organization, created_by: coach)

      patch "#{path}/#{block.id}", params: { block: forged.except(:version).merge(name: "Editado") },
                                   headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(block.reload).to have_attributes(name: "Editado", organization_id: organization.id, created_by_id: coach.id,
                                              source: "manual", copied_from_id: nil, source_session_id: nil, version: 2)
    end

    it "ignores position and ids inside exercise and slot rows" do
      session = create(:block, organization: organization)
      post path, params: { kind: "training_week", name: "W",
                           slots: [ { child_block_id: session.id, day_offset: 1, position: 7, parent_block_id: SecureRandom.uuid } ] },
                 headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json["slots"].first).to include("position" => 0, "day_offset" => 1)
      expect(BlockSlot.last.parent_block_id).to eq(json["id"])
    end
  end

  describe "PATCH with references out of reach" do
    let(:session) { create(:block, organization: organization, created_by: coach, sport: "strength") }
    let(:week) { create(:block, :week, organization: organization, created_by: coach) }

    before do
      create(:block_exercise, block: session, exercise: squat)
      create(:block_slot, parent_block: week, child_block: session, day_offset: 2)
    end

    it "is 422 (never 404) for an exercise of another organization or an unpublished global one, keeping the rows" do
      foreign = create(:exercise, organization: create(:organization))
      global_draft = create(:exercise, status: "draft")

      [ foreign, global_draft ].each do |exercise|
        patch "#{path}/#{session.id}", params: { exercises: [ { exercise_id: exercise.id } ] }, headers: auth_header_for(coach),
                                       as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.exercises.outside_library"))
      end
      expect(session.reload.block_exercises.map(&:exercise_id)).to eq([ squat.id ])
      expect(session.version).to eq(1)
    end

    it "is 422 for a child block of another organization or an unknown id, keeping the slots" do
      [ create(:block).id, SecureRandom.uuid, "not-a-uuid" ].each do |child_id|
        patch "#{path}/#{week.id}", params: { slots: [ { child_block_id: child_id, day_offset: 0 } ] },
                                    headers: auth_header_for(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), child_id
        expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.slots.outside_organization"))
      end
      expect(week.reload.slots.map(&:child_block_id)).to eq([ session.id ])
    end

    it "is 422 for a session moved into a program directly and for a non-week-start offset" do
      program = create(:block, :program, organization: organization)

      patch "#{path}/#{program.id}", params: { slots: [ { child_block_id: session.id, day_offset: 0 } ] },
                                     headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      patch "#{path}/#{program.id}", params: { slots: [ { child_block_id: week.id, day_offset: 3 } ] },
                                     headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block_slot.attributes.day_offset.not_week_start"))
      expect(program.reload.slots).to be_empty
    end

    it "is 422 for an indirect cycle through a week-less chain of programs" do
      inner = create(:block, :program, organization: organization)
      middle = create(:block, :program, organization: organization)
      outer = create(:block, :program, organization: organization)
      create(:block_slot, parent_block: middle, child_block: inner)
      create(:block_slot, parent_block: outer, child_block: middle)

      patch "#{path}/#{inner.id}", params: { slots: [ { child_block_id: outer.id, day_offset: 0 } ] },
                                   headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.slots.cycle"))
      expect(inner.reload).to have_attributes(version: 1, slots: [])
    end

    it "is 409 for a stale version without applying the slots, then 200 with the current one" do
      program = create(:block, :program, organization: organization, version: 2)

      patch "#{path}/#{program.id}", params: { version: 1, slots: [ { child_block_id: week.id, day_offset: 0 } ] },
                                     headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:conflict)
      expect(json["current_version"]).to eq(2)
      expect(program.reload.slots).to be_empty

      patch "#{path}/#{program.id}", params: { version: 2, slots: [ { child_block_id: week.id, day_offset: 0 } ] },
                                     headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:ok)
      expect(json).to include("version" => 3, "items_count" => 1, "length_days" => 7)
    end

    it "is 422 for a version that is not an integer" do
      patch "#{path}/#{session.id}", params: { version: "dos", name: "Y" }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(session.reload.name).not_to eq("Y")
    end
  end

  describe "order through the API" do
    it "keeps the array order of same-day slots, renumbering positions per day, on create and on replace" do
      a, b, c = %w[A B C].map { |name| create(:block, organization: organization, name: name) }
      post path, params: { kind: "training_week", name: "W",
                           slots: [ { child_block_id: c.id, day_offset: 3 }, { child_block_id: a.id, day_offset: 0 },
                                    { child_block_id: b.id, day_offset: 3 }, { child_block_id: a.id, day_offset: 3 } ] },
                 headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:created)
      expect(json["slots"].map { |slot| [ slot["day_offset"], slot["position"], slot.dig("child", "name") ] })
        .to eq([ [ 0, 0, "A" ], [ 3, 0, "C" ], [ 3, 1, "B" ], [ 3, 2, "A" ] ])

      get "#{path}/#{json['id']}/schedule", headers: auth_header_for(coach)
      expect(json["days"].map { |day| [ day["day_offset"], day["sessions"].map { |s| s.dig("block", "name") } ] })
        .to eq([ [ 0, [ "A" ] ], [ 3, %w[C B A] ] ])
    end

    it "renumbers exercise positions in array order when they are replaced" do
      lunge = create(:exercise, name: "Zancada")
      session = create(:block, organization: organization)
      create(:block_exercise, block: session, exercise: squat, position: 0)

      patch "#{path}/#{session.id}", params: { exercises: [ { exercise_id: lunge.id }, { exercise_id: squat.id },
                                                            { exercise_id: lunge.id, sets: 1 } ] },
                                     headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(json["exercises"].map { |row| [ row["position"], row.dig("exercise", "name") ] })
        .to eq([ [ 0, "Zancada" ], [ 1, "Sentadilla" ], [ 2, "Zancada" ] ])
    end
  end

  describe "duplicate" do
    it "copies a session's exercises (not shared) and leaves the original untouched" do
      session = create(:block, :published, organization: organization, created_by: coach, version: 3)
      create(:block_exercise, block: session, exercise: squat, sets: 4)

      post "#{path}/#{session.id}/duplicate", headers: auth_header_for(other_coach)

      expect(response).to have_http_status(:created)
      expect(json).to include("status" => "draft", "version" => 1, "created_by_id" => other_coach.id, "items_count" => 1)
      expect(json["exercises"].first["id"]).not_to eq(session.block_exercises.first.id)
      expect(session.reload).to have_attributes(status: "published", version: 3)
    end
  end

  describe "numbers too large for the database" do
    it "is 422, not a 500, for an exercise count above the integer column" do
      post path, params: { kind: "training_session", name: "S", exercises: [ { exercise_id: squat.id, sets: 10**12 } ] },
                 headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.count).to eq(0)
    end

    it "is 422, not a 500, for a day_offset above the integer column" do
      week = create(:block, :week, organization: organization)
      post path, params: { kind: "training_program", name: "P",
                           slots: [ { child_block_id: week.id, day_offset: 7 * 10**12 } ] },
                 headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.where(kind: "training_program")).to be_empty
    end
  end

  describe "GET index cost" do
    def index_queries
      count = 0
      callback = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        get path, headers: auth_header_for(owner)
      end
      expect(response).to have_http_status(:ok)
      count
    end

    def add_blocks
      session = create(:block, organization: organization)
      create(:block_exercise, block: session, exercise: squat)
      week = create(:block, :week, organization: organization)
      create(:block_slot, parent_block: week, child_block: session)
    end

    it "doesn't grow with the number of blocks (no N+1)" do
      owner
      add_blocks
      baseline = index_queries
      3.times { add_blocks }

      expect(index_queries).to eq(baseline)
      expect(json.size).to eq(8)
    end
  end
end

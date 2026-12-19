# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: an organization's reusable blocks (sessions, weeks, programs).
RSpec.describe "V1::Blocks", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:outsider) { create(:user, :coach) }
  let(:path) { "/v1/organizations/#{organization.id}/blocks" }
  let(:squat) { create(:exercise, name: "Sentadilla") }
  let(:lunge) { create(:exercise, name: "Zancada") }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def json
    response.parsed_body
  end

  def create_via_api(user, body)
    post path, params: body, headers: auth_header_for(user), as: :json
    expect(response).to have_http_status(:created), response.body
    json
  end

  def week_slots(*pairs)
    pairs.map { |child_id, day| { child_block_id: child_id, day_offset: day } }
  end

  describe "acceptance criterion" do
    let(:client) { create(:profile, sport: "strength").user }
    let(:plan_session) { create(:session, training_plan: create(:training_plan, user: client), type: "strength") }

    before do
      create(:coach_client, :active, organization: organization, coach: coach, client: client)
      create(:session_exercise, session: plan_session, exercise: squat, position: 1, sets: 5, reps: "5", rpe: 8)
      create(:session_exercise, session: plan_session, exercise: lunge, position: 2, sets: 3, reps: "10", rpe: 7)
    end

    it "creates a 4-week program from 3 saved sessions without re-entering any exercise" do
      headers = auth_header_for(coach)
      # Session 1 comes from a client's plan; sessions 2 and 3 are typed once.
      post "#{path}/from_session", params: { session_id: plan_session.id, name: "Fuerza A" }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
      strength = json
      run = create_via_api(coach, kind: "training_session", name: "Rodaje", sport: "road", session_type: "run",
                                  exercises: [ { exercise_id: lunge.id, duration_seconds: 2400 } ])
      long_run = create_via_api(coach, kind: "training_session", name: "Tirada larga", sport: "road",
                                       exercises: [ { exercise_id: lunge.id, distance_m: 15_000 } ])
      exercise_rows = BlockExercise.count

      week = create_via_api(coach, kind: "training_week", name: "Semana base",
                                   slots: week_slots([ strength["id"], 0 ], [ run["id"], 2 ], [ long_run["id"], 4 ]))
      program = create_via_api(coach, kind: "training_program", name: "Bloque 4 semanas",
                                      slots: [ 0, 7, 14, 21 ].map { |day| { child_block_id: week["id"], day_offset: day } })

      expect(program["length_days"]).to eq(28)
      get "#{path}/#{program['id']}/schedule", headers: headers
      expect(response).to have_http_status(:ok)
      sessions = json["days"].flat_map { |day| day["sessions"] }
      expect(sessions.size).to eq(12)
      expect(json["days"].map { |day| day["day_offset"] }).to eq([ 0, 2, 4, 7, 9, 11, 14, 16, 18, 21, 23, 25 ])
      expect(json["length_days"]).to eq(28)
      expect(sessions.map { |s| s.dig("block", "id") }.uniq).to contain_exactly(strength["id"], run["id"], long_run["id"])
      expect(BlockExercise.count).to eq(exercise_rows)
      expect(BlockExercise.distinct.pluck(:block_id)).to contain_exactly(strength["id"], run["id"], long_run["id"])
      expect(strength).to include("source" => "plan", "source_session_id" => plan_session.id, "sport" => "strength",
                                  "session_type" => "strength", "items_count" => 2)
    end
  end

  describe "POST" do
    it "creates a draft session block with its exercises in order (flat body)" do
      body = create_via_api(coach, kind: "training_session", name: "Pierna", sport: "strength", tags: %w[pierna],
                                   exercises: [ { exercise_id: lunge.id, sets: 3, reps: "10", metrics: { rir: 2 } },
                                                { exercise_id: squat.id, sets: 5, reps: "5" } ])

      expect(body.keys).to match_array(%w[id kind name description sport session_type tags status target source
                                          organization_id created_by_id copied_from_id source_session_id version
                                          items_count nutrition created_at updated_at length_days exercises origin
                                         allow_substitutions])
      expect(body).to include("kind" => "training_session", "status" => "draft", "source" => "manual", "version" => 1,
                              "nutrition" => nil, "target" => nil,
                              "organization_id" => organization.id, "created_by_id" => coach.id, "items_count" => 2,
                              "length_days" => 1, "tags" => %w[pierna])
      expect(body["exercises"].map { |row| [ row["position"], row.dig("exercise", "name") ] })
        .to eq([ [ 0, "Zancada" ], [ 1, "Sentadilla" ] ])
      expect(body["exercises"].first).to include("sets" => 3, "reps" => "10", "metrics" => { "rir" => 2 })
      expect(body["exercises"].first["exercise"].keys).to match_array(%w[id name type muscle_group sport image_url])
    end

    it "accepts a body wrapped under `block`" do
      post path, params: { block: { kind: "training_week", name: "Semana" } }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json).to include("kind" => "training_week", "slots" => [], "length_days" => 7, "items_count" => 0)
    end

    it "returns 422 for exercises on a nutrition kind, an exercise out of the library and a metric outside the sport" do
      foreign = create(:exercise, organization: create(:organization))
      [
        { kind: "meal", name: "Desayuno", exercises: [ { exercise_id: squat.id } ] },
        { kind: "training_session", name: "X", exercises: [ { exercise_id: foreign.id } ] },
        { kind: "training_session", name: "X", sport: "trail", exercises: [ { exercise_id: squat.id, metrics: { rounds: 3 } } ] },
        { kind: "training_session", name: "X", exercises: nil }
      ].each do |body|
        post path, params: body, headers: auth_header_for(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), body.inspect
        expect(json["error"]).to be_present
      end
      expect(Block.count).to eq(0)
    end

    it "returns 422 when an exercise's metrics is not an object, instead of saving it empty" do
      [ 5, "rpe", [ 1, 2 ] ].each do |metrics|
        post path, params: { kind: "training_session", name: "X", exercises: [ { exercise_id: squat.id, metrics: metrics } ] },
                   headers: auth_header_for(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), metrics.inspect
        expect(json["error"]).to be_present
      end
      expect(Block.count).to eq(0)
    end

    it "returns 422 with a localized message for a day outside the week and a week inside a week" do
      session = create(:block, organization: organization)
      week = create(:block, :week, organization: organization)

      post path, params: { kind: "training_week", name: "W", slots: week_slots([ session.id, 9 ]) },
                 headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block_slot.attributes.day_offset.outside_week"))

      post path, params: { kind: "training_week", name: "W", slots: week_slots([ week.id, 0 ]) },
                 headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 422 for a child block of another organization" do
      post path, params: { kind: "training_week", name: "W", slots: week_slots([ create(:block).id, 0 ]) },
                 headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.slots.outside_organization"))
    end
  end

  describe "GET index" do
    let!(:pierna) do
      create(:block, :published, organization: organization, name: "Pierna fuerza", sport: "strength", tags: %w[pierna base],
                                 created_by: coach)
    end
    let!(:rodaje) { create(:block, organization: organization, name: "Rodaje suave", sport: "road", source: "plan") }
    let!(:semana) { create(:block, :week, organization: organization, name: "Semana base", created_by: coach) }
    let!(:programa) { create(:block, :program, organization: organization, name: "Programa", created_by: owner) }

    before do
      create(:block, organization: create(:organization), name: "Pierna ajena")
      create(:block_exercise, block: pierna, exercise: squat)
      create(:block_exercise, block: pierna, exercise: lunge)
      create(:block_slot, parent_block: semana, child_block: rodaje, day_offset: 1)
    end

    def names(params = {})
      get path, params: params, headers: auth_header_for(coach)
      expect(response).to have_http_status(:ok)
      json.map { |block| block["name"] }
    end

    it "lists only this organization's blocks ordered by name, with items_count" do
      expect(names).to eq([ "Pierna fuerza", "Programa", "Rodaje suave", "Semana base" ])
      expect(json.to_h { |block| [ block["name"], block["items_count"] ] })
        .to eq("Pierna fuerza" => 2, "Programa" => 0, "Rodaje suave" => 0, "Semana base" => 1)
    end

    it "filters by q (accent-insensitive), kind list, sport, status, source, tags, exercise and mine" do
      expect(names(q: "PIÉRNA")).to eq([ "Pierna fuerza" ])
      expect(names(kind: "training_week,training_program")).to eq([ "Programa", "Semana base" ])
      expect(names(sport: "road")).to eq([ "Rodaje suave" ])
      expect(names(status: "published")).to eq([ "Pierna fuerza" ])
      expect(names(source: "plan")).to eq([ "Rodaje suave" ])
      expect(names(tags: "pierna,base")).to eq([ "Pierna fuerza" ])
      expect(names(tags: "pierna,otra")).to eq([])
      expect(names(exercise_id: squat.id)).to eq([ "Pierna fuerza" ])
      expect(names(mine: "true")).to eq([ "Pierna fuerza", "Semana base" ])
      expect(names(session_type: "run")).to eq([])
    end
  end

  describe "GET show" do
    it "returns a composite with its slots, each child summarized" do
      session = create(:block, organization: organization, name: "Fuerza")
      create(:block_exercise, block: session)
      week = create(:block, :week, organization: organization)
      create(:block_slot, parent_block: week, child_block: session, day_offset: 3)

      get "#{path}/#{week.id}", headers: auth_header_for(assistant)

      expect(response).to have_http_status(:ok)
      expect(json["slots"].size).to eq(1)
      expect(json["slots"].first).to include("day_offset" => 3, "position" => 0)
      expect(json["slots"].first["child"]).to include("id" => session.id, "name" => "Fuerza", "items_count" => 1)
      expect(json).not_to have_key("exercises")
    end

    it "is 404 for another organization's block and for a non-member" do
      foreign = create(:block)

      get "#{path}/#{foreign.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)

      get "#{path}/#{create(:block, organization: organization).id}", headers: auth_header_for(outsider)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH" do
    let(:block) { create(:block, organization: organization, created_by: coach, sport: "strength") }

    it "updates, replaces exercises when sent and increments the version" do
      patch "#{path}/#{block.id}", params: { name: "Nuevo", version: 1, exercises: [ { exercise_id: squat.id } ] },
                                   headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include("name" => "Nuevo", "version" => 2, "items_count" => 1)

      patch "#{path}/#{block.id}", params: { description: "Sin tocar ejercicios" }, headers: auth_header_for(coach), as: :json
      expect(json).to include("version" => 3, "items_count" => 1)
    end

    it "returns 409 with the current version when the sent version is stale" do
      block.update!(version: 3)

      patch "#{path}/#{block.id}", params: { name: "Tarde", version: 2 }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:conflict)
      expect(json).to eq("error" => I18n.t("errors.blocks.stale_version"), "current_version" => 3)
      expect(block.reload.name).not_to eq("Tarde")
    end

    it "returns 422 when changing the kind" do
      patch "#{path}/#{block.id}", params: { kind: "training_week" }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.kind.immutable"))
    end

    it "returns 422 for a cycle (a program containing itself or an ancestor)" do
      inner = create(:block, :program, organization: organization)
      outer = create(:block, :program, organization: organization)
      create(:block_slot, parent_block: outer, child_block: inner)

      patch "#{path}/#{inner.id}", params: { slots: week_slots([ inner.id, 0 ]) }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.slots.cycle"))

      patch "#{path}/#{inner.id}", params: { slots: week_slots([ outer.id, 7 ]) }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(inner.reload.slots).to be_empty
    end
  end

  describe "DELETE" do
    it "returns 422 for a block used by another block, 204 otherwise" do
      session = create(:block, organization: organization, created_by: coach)
      create(:block_slot, parent_block: create(:block, :week, organization: organization), child_block: session)

      delete "#{path}/#{session.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq(I18n.t("errors.blocks.in_use"))

      BlockSlot.delete_all
      delete "#{path}/#{session.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:no_content)
      expect(Block.exists?(session.id)).to be(false)
    end
  end

  describe "POST duplicate" do
    it "creates a draft copy pointing to the same children" do
      child = create(:block, organization: organization)
      week = create(:block, :week, :published, organization: organization, name: "Semana")
      create(:block_slot, parent_block: week, child_block: child, day_offset: 2)

      post "#{path}/#{week.id}/duplicate", headers: auth_header_for(assistant)

      expect(response).to have_http_status(:created)
      expect(json).to include("name" => "Semana", "status" => "draft", "copied_from_id" => week.id,
                              "created_by_id" => assistant.id, "version" => 1)
      expect(json["slots"].map { |slot| slot.dig("child", "id") }).to eq([ child.id ])
    end
  end

  describe "POST from_session" do
    let(:client) { create(:profile, sport: "trail").user }
    let(:plan_session) { create(:session, training_plan: create(:training_plan, user: client), type: "run_quality") }

    before { create(:session_exercise, session: plan_session, exercise: squat, rpe: 8) }

    def save_session(user, extra = {})
      post "#{path}/from_session", params: { session_id: plan_session.id, name: "Series" }.merge(extra),
                                   headers: auth_header_for(user), as: :json
    end

    it "saves a session of a client in reach as a plan-sourced block" do
      create(:coach_client, :archived, organization: organization, coach: coach, client: client)

      save_session(coach)

      expect(response).to have_http_status(:created)
      expect(json).to include("kind" => "training_session", "source" => "plan", "sport" => "trail",
                              "session_type" => "run_quality", "items_count" => 1)
      expect(json["exercises"].first["metrics"]).to eq("rpe" => 8)
    end

    it "is 404 for a session out of the user's reach, of an invited link or unknown" do
      link = create(:coach_client, :active, organization: organization, coach: other_coach, client: client)

      save_session(coach)
      expect(response).to have_http_status(:not_found)

      link.update!(status: "invited")
      save_session(owner)
      expect(response).to have_http_status(:not_found)

      post "#{path}/from_session", params: { session_id: SecureRandom.uuid, name: "X" }, headers: auth_header_for(owner),
                                   as: :json
      expect(response).to have_http_status(:not_found)
      expect(Block.count).to eq(0)
    end

    it "is 403 when an assistant asks for a published block" do
      link = create(:coach_client, :active, organization: organization, coach: coach, client: client)
      create(:coach_client_assistant, coach_client: link, assistant: assistant)

      save_session(assistant, status: "published")
      expect(response).to have_http_status(:forbidden)

      save_session(assistant)
      expect(response).to have_http_status(:created)
    end
  end

  describe "GET schedule" do
    it "returns the days with their sessions; a 422 if the tree is too deep" do
      session = create(:block, organization: organization, name: "Fuerza")
      week = create(:block, :week, organization: organization)
      create(:block_slot, parent_block: week, child_block: session, day_offset: 5)

      get "#{path}/#{week.id}/schedule", headers: auth_header_for(assistant)

      expect(response).to have_http_status(:ok)
      expect(json["block_id"]).to eq(week.id)
      expect(json["length_days"]).to eq(7)
      expect(json["days"]).to match([ { "day_offset" => 5, "sessions" => [ { "position" => 0, "block" => a_hash_including("id" => session.id, "name" => "Fuerza") } ] } ])

      programs = Array.new(4) { create(:block, :program, organization: organization) }
      create(:block_slot, parent_block: programs[0], child_block: week)
      programs.each_cons(2) { |child, parent| create(:block_slot, parent_block: parent, child_block: child) }
      get "#{path}/#{programs.last.id}/schedule", headers: auth_header_for(owner)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq(I18n.t("errors.blocks.too_deep"))
    end

    it "is 404 for another organization's block" do
      get "#{path}/#{create(:block).id}/schedule", headers: auth_header_for(owner)

      expect(response).to have_http_status(:not_found)
    end
  end

  # Every role × action, with the library cells (edit_library / publish_library).
  describe "permissions" do
    let(:coach_draft) { create(:block, organization: organization, created_by: coach) }
    let(:coach_published) { create(:block, :published, organization: organization, created_by: coach) }

    def status_for(user, action)
      headers = auth_header_for(user)
      case action
      when :index then get path, headers: headers
      when :show then get "#{path}/#{coach_draft.id}", headers: headers
      when :create_draft then post path, params: { kind: "training_session", name: "N" }, headers: headers, as: :json
      when :create_published
        post path, params: { kind: "training_session", name: "N", status: "published" }, headers: headers, as: :json
      when :update_draft then patch "#{path}/#{coach_draft.id}", params: { name: "E" }, headers: headers, as: :json
      when :update_published then patch "#{path}/#{coach_published.id}", params: { name: "E" }, headers: headers, as: :json
      when :publish then patch "#{path}/#{coach_draft.id}", params: { status: "published" }, headers: headers, as: :json
      when :destroy then delete "#{path}/#{coach_draft.id}", headers: headers
      when :duplicate then post "#{path}/#{coach_published.id}/duplicate", headers: headers
      end
      response.status
    end

    {
      owner: { index: 200, show: 200, create_draft: 201, create_published: 201, update_draft: 200, update_published: 200,
               publish: 200, destroy: 204, duplicate: 201 },
      coach: { index: 200, show: 200, create_draft: 201, create_published: 201, update_draft: 200, update_published: 200,
               publish: 200, destroy: 204, duplicate: 201 },
      other_coach: { index: 200, show: 200, create_draft: 201, create_published: 201, update_draft: 200,
                     update_published: 200, publish: 403, destroy: 403, duplicate: 201 },
      assistant: { index: 200, show: 200, create_draft: 201, create_published: 403, update_draft: 200,
                   update_published: 403, publish: 403, destroy: 403, duplicate: 201 },
      outsider: { index: 404, show: 404, create_draft: 404, create_published: 404, update_draft: 404,
                  update_published: 404, publish: 404, destroy: 404, duplicate: 404 }
    }.each do |role, expected|
      expected.each do |action, code|
        it "#{role} #{action} → #{code}" do
          expect(status_for(public_send(role), action)).to eq(code)
        end
      end
    end

    it "returns 401 without a token" do
      get path

      expect(response).to have_http_status(:unauthorized)
    end
  end
end

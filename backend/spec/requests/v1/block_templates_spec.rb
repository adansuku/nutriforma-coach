# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: the global block templates of Nutriforma through the API:
# listed with `origin`, read-only, duplicated deep, scaled into a copy and
# applied to a client's calendar.
RSpec.describe "V1 block templates", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:path) { "/v1/organizations/#{organization.id}/blocks" }

  let(:session) { global_session(name: "Técnica de pádel", sport: "padel", session_type: "technique") }
  let(:week) { global_composite("training_week", { 0 => session, 3 => session }, name: "Semana de pádel", sport: "padel") }
  let(:retired) { global_session(name: "Retirada", status: "draft") }
  let(:foreign) { create(:block, :published) }
  let(:day) do
    create(:block, :nutrition_day, :global, name: "Día tipo").tap do |block|
      create(:block_recipe, block: block, recipe: create(:recipe, kcal: 500), servings: 2)
    end
  end

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def json
    response.parsed_body
  end

  def call(verb, route, user: coach, **body)
    public_send(verb, "#{path}#{route}", params: (body if body.any?), headers: auth_header_for(user), as: :json)
    response
  end

  describe "GET list" do
    before do
      week
      retired
      foreign
      create(:block, organization: organization, name: "Propio")
    end

    def list(**filters)
      get path, params: filters, headers: auth_header_for(coach)
      json.map { |block| block.values_at("name", "origin") }
    end

    it "keeps listing only the organization's blocks by default" do
      expect(list).to eq([ %w[Propio organization] ])
    end

    it "lists the published templates with origin=global, and both with all" do
      expect(list(origin: "global")).to eq([ [ "Semana de pádel", "global" ], [ "Técnica de pádel", "global" ] ])
      expect(list(origin: "all").map(&:first)).to eq([ "Propio", "Semana de pádel", "Técnica de pádel" ])
      expect(list(origin: "global", sport: "padel", kind: "training_week").map(&:first)).to eq([ "Semana de pádel" ])
      expect(list(origin: "nope")).to eq([])
    end

    it "lists the same templates to every member, and none to anyone else" do
      [ owner, assistant ].each do |user|
        get path, params: { origin: "global" }, headers: auth_header_for(user)
        expect(json.pluck("name")).to eq([ "Semana de pádel", "Técnica de pádel" ])
      end

      [ create(:user), create(:membership, :owner).user ].each do |user|
        get path, params: { origin: "global" }, headers: auth_header_for(user)
        expect(response).to have_http_status(:not_found)
      end
      get path, params: { origin: "global" }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET show and schedule" do
    it "shows a template and its children to any member" do
      [ owner, coach, assistant ].each { |user| expect(call(:get, "/#{week.id}", user: user)).to have_http_status(:ok) }

      expect(json).to include("origin" => "global", "organization_id" => nil, "status" => "published", "length_days" => 7)
      expect(json["slots"].map { |slot| slot["child"].slice("id", "origin") }.uniq)
        .to eq([ { "id" => session.id, "origin" => "global" } ])
    end

    it "expands its schedule" do
      call(:get, "/#{week.id}/schedule")

      expect(json["days"].map { |d| d["day_offset"] }).to eq([ 0, 3 ])
    end

    it "shows the nutrition of a nutrition day" do
      call(:get, "/#{day.id}")

      expect(json["nutrition"]["totals"]).to include("kcal" => 1000)
      expect(json["recipes"].size).to eq(1)
    end
  end

  describe "read-only" do
    it "is 403 to edit, delete or scale in place for every role, leaving it untouched" do
      before = [ week, session, day ].map { |block| block.reload.attributes }

      [ owner, coach, assistant ].each do |user|
        [ call(:patch, "/#{week.id}", user: user, name: "X"), call(:patch, "/#{week.id}", user: user, status: "draft"),
          call(:delete, "/#{week.id}", user: user),
          call(:post, "/#{day.id}/scale", user: user, target_kcal: 800, in_place: true) ].each do |answer|
          expect(answer).to have_http_status(:forbidden)
          expect(json["error"]).to eq(I18n.t("errors.blocks.global_read_only"))
        end
      end
      expect([ week, session, day ].map { |block| block.reload.attributes }).to eq(before)
    end

    it "can't be put inside an own composite" do
      expect(call(:post, "", kind: "training_week", name: "Mía", slots: [ { child_block_id: session.id, day_offset: 0 } ]))
        .to have_http_status(:unprocessable_content)
      expect(Block.where(organization: organization)).to be_empty
    end

    it "ignores a catalog_key or an organization sent in the body" do
      call(:post, "", kind: "training_session", name: "Mía", catalog_key: "mine", organization_id: nil)

      expect(response).to have_http_status(:created)
      expect(Block.find(json["id"])).to have_attributes(organization_id: organization.id, catalog_key: nil)
    end
  end

  describe "out of reach" do
    it "is 404 on every route for a retired template and another organization's block" do
      [ retired, foreign ].each do |block|
        [ call(:get, "/#{block.id}"), call(:get, "/#{block.id}/schedule"), call(:patch, "/#{block.id}", name: "X"),
          call(:delete, "/#{block.id}"), call(:post, "/#{block.id}/duplicate"),
          call(:post, "/#{block.id}/scale", target_kcal: 800) ].each { |answer| expect(answer).to have_http_status(:not_found) }
      end
    end

    it "is 404 for someone who is not a member, even a published template" do
      week

      expect(call(:get, "/#{week.id}", user: create(:user, :coach))).to have_http_status(:not_found)
      expect(call(:post, "/#{week.id}/duplicate", user: create(:user))).to have_http_status(:not_found)
      expect(call(:post, "/#{day.id}/scale", user: create(:membership, :owner).user, target_kcal: 800))
        .to have_http_status(:not_found)
      expect(Block.where.not(organization_id: nil)).to be_empty
    end
  end

  describe "POST duplicate" do
    it "copies the template with its children into the organization, as drafts" do
      week

      expect { call(:post, "/#{week.id}/duplicate", user: assistant) }
        .to change { Block.where(organization: organization).count }.by(2)

      expect(response).to have_http_status(:created)
      expect(json).to include("origin" => "organization", "organization_id" => organization.id, "status" => "draft",
                              "copied_from_id" => week.id, "created_by_id" => assistant.id)
      expect(json["slots"].map { |slot| slot["child"].values_at("origin", "copied_from_id") }.uniq)
        .to eq([ [ "organization", session.id ] ])
    end

    it "gives a copy that can be edited, exercises included" do
      call(:post, "/#{session.id}/duplicate")
      rows = json["exercises"].map { |row| { exercise_id: row["exercise"]["id"], sets: 9 } }

      expect(call(:patch, "/#{json["id"]}", name: "Mi técnica", exercises: rows)).to have_http_status(:ok)
      expect(json["exercises"].map { |row| row["sets"] }).to eq([ 9, 9 ])
      expect(session.reload.block_exercises.map(&:sets)).to eq([ 3, 4 ])
    end
  end

  describe "POST scale" do
    it "scales into an own draft copy, leaving the template as it was" do
      call(:post, "/#{day.id}/scale", user: assistant, target_kcal: 1500)

      expect(response).to have_http_status(:created)
      expect(json).to include("origin" => "organization", "status" => "draft", "copied_from_id" => day.id,
                              "target" => { "kcal" => 1500 })
      expect(json["nutrition"]["totals"]["kcal"]).to eq(1500)
      expect(day.reload.block_recipes.sole.servings).to eq(2.0)
    end
  end

  describe "POST calendar/apply" do
    let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
    let(:base) { "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar" }

    def apply(block, user: coach)
      post "#{base}/apply", params: { block_id: block.id, starts_on: "2027-01-04" }, headers: auth_header_for(user), as: :json
      response
    end

    it "applies a published template as it is, traced to it, and undo puts the calendar back" do
      expect(apply(week)).to have_http_status(:created)

      expect(json["operation"]).to include("block_id" => week.id, "reapplicable" => true)
      sessions = Session.joins(:training_plan).where(training_plans: { user_id: link.client_id })
      expect(sessions.map { |row| [ row.name, row.source_block_id, row.session_exercises.size ] })
        .to eq([ [ "Técnica de pádel", session.id, 2 ] ] * 2)
      expect(Block.where(organization: organization)).to be_empty

      post "#{base}/undo", headers: auth_header_for(coach)
      expect(response).to have_http_status(:ok)
      expect(sessions.reload).to be_empty
    end

    it "is 404 for a retired template or another organization's block" do
      [ retired, foreign ].each { |block| expect(apply(block)).to have_http_status(:not_found) }
    end

    it "needs assign_plans on that client, as any other block" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      refused = { assistant => :forbidden, member("assistant") => :not_found, member("coach") => :not_found,
                  link.client => :not_found, create(:membership, :owner).user => :not_found }

      refused.each { |user, status| expect(apply(session, user: user)).to have_http_status(status) }
      expect(CalendarOperation.count).to eq(0)
      expect(apply(session, user: owner)).to have_http_status(:created)
    end
  end
end

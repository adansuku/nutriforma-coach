# frozen_string_literal: true

require "rails_helper"

# NUTRI-115: filtering by gym also brings the strength content, on every
# list, without widening who sees what: another organization's private items,
# and the drafts of the global catalog, stay out for both sports.
RSpec.describe "Gym filter and permissions", type: :request do
  let(:organization) { create(:organization) }
  let(:published) { [ "Global gym", "Global strength" ] }
  let(:own) { [ "Own gym", "Own gym draft", "Own strength", "Own strength draft" ] }

  before do
    foreign = create(:organization)
    %w[gym strength].each do |sport|
      { "Global" => [ nil, "published" ], "Global draft" => [ nil, "draft" ],
        "Own" => [ organization, "published" ], "Own draft" => [ organization, "draft" ],
        "Foreign" => [ foreign, "published" ] }.each do |label, (owner, status)|
        name = label.sub(/\A\w+/) { |origin| "#{origin} #{sport}" }
        create(:exercise, name: name, sport: sport, organization: owner, status: status)
        create(:block, *(:global unless owner), name: name, sport: sport, organization: owner, status: status)
      end
    end
  end

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def api_names(path, user, **params)
    get path, params: { sport: "gym", **params }, headers: auth_header_for(user)
    expect(response).to have_http_status(:ok)
    response.parsed_body.pluck("name")
  end

  def panel_names(path, selector, **params)
    get path, params: { sport: "gym", **params }
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body).css(selector).map { |node| node.text.squish }
  end

  it "shows an athlete only published global exercises, also as alternatives" do
    athlete = create(:profile, sport: "gym").user
    create(:coach_client, :active, organization: organization, client: athlete)

    expect(api_names("/v1/exercises", athlete)).to match_array(published)

    get "/v1/exercises", params: { alternative_to: Exercise.find_by!(name: "Global gym").id }, headers: auth_header_for(athlete)
    expect(response.parsed_body.pluck("name")).to eq([ "Global strength" ])
  end

  %w[owner coach assistant].each do |role|
    it "shows the #{role} their organization's items and the published global ones in the API", :aggregate_failures do
      user = member(role)
      blocks = "/v1/organizations/#{organization.id}/blocks"

      expect(api_names("/v1/organizations/#{organization.id}/library/exercises", user)).to match_array(published + own)
      expect(api_names(blocks, user)).to match_array(own)
      expect(api_names(blocks, user, origin: "global")).to match_array(published)
      expect(api_names(blocks, user, origin: "all")).to match_array(published + own)
    end

    it "shows the #{role} the same in the panel", :aggregate_failures do
      sign_in_coach(member(role))

      expect(panel_names("/admin/panel/library/exercises", "#library_list .library-row-name")).to match_array(published + own)
      expect(panel_names("/admin/panel/library/templates", "#library_list .template-name")).to match_array(published)
      expect(panel_names("/admin/panel/blocks", "#blocks_list li[id^='block_'] a.font-semibold, #blocks_list li[id^='block_'] span.font-semibold",
                         kind: "training_session")).to match_array(own)
    end
  end

  it "shows the staff the global catalog, drafts included, and no private item" do
    sign_in create(:admin), scope: :admin

    get "/admin/exercises", params: { filter: "gym" }

    expect(response.body).to include(*published, "Global gym draft", "Global strength draft")
    expect(response.body).not_to match(/(Own|Foreign) (gym|strength)/)
  end

  it "gives the AI of an organization its own published exercises and the published global ones" do
    brief = Ai::Brief.new(kind: "training_session", sport: "gym")

    expect(Ai::CandidateExercises.for(organization: organization, brief: brief).map(&:name))
      .to eq([ "Global gym", "Global strength", "Own gym", "Own strength" ])
  end
end

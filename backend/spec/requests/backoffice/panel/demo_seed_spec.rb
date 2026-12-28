# frozen_string_literal: true

require "rails_helper"

# NUTRI-065: after `demo:seed` the coach panel shows data in every section and
# the demo team can sign in.
RSpec.describe "Coach panel with the demo organization", type: :request do
  before do
    seed_catalog!
    Demo::SeedCoachOrganization.call
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def text
    page.text.squish
  end

  def client_name(key)
    I18n.t("demo.clients.#{key}.name")
  end

  it "lets the demo team sign in and shows each of them their own panel", :aggregate_failures do
    sign_in_as("owner")
    expect(response).to redirect_to("/admin/panel")
    expect_owner_sections
    expect_coach_view
    expect_assistant_view
    expect_client_files
  end

  def sign_in_as(role)
    sign_in_coach(User.find_by!(email: "#{role}@demo.nutriforma.dev"), password: Demo::Accounts::PASSWORD)
  end

  def expect_owner_sections
    sections = {
      "/admin/panel" => [ client_name(:boxing) ],
      "/admin/panel/clients" => [ *Demo::Accounts::CLIENTS.map { |client| client_name(client[:key]) } ],
      "/admin/panel/library/exercises" => [ I18n.t("demo.library.exercises.combo_bag.name") ],
      "/admin/panel/library/recipes" => [ I18n.t("demo.library.recipes.carb_bowl.name") ],
      "/admin/panel/blocks?kind=training_session" => [ I18n.t("demo.blocks.sessions.boxing_technique") ],
      "/admin/panel/blocks?kind=training_program" => [ I18n.t("demo.blocks.programs.gym"), I18n.t("demo.blocks.programs.boxing") ],
      "/admin/panel/blocks?kind=nutrition_week" => [ I18n.t("demo.blocks.nutrition.week") ],
      "/admin/panel/calendar" => [ client_name(:boxing) ],
      "/admin/panel/checkins" => [ client_name(:boxing) ],
      "/admin/panel/messages" => [ client_name(:hyrox) ],
      "/admin/panel/notices" => [ client_name(:padel_match), client_name(:gym_fat_loss) ]
    }

    sections.each do |path, expected|
      get path

      expect(response).to have_http_status(:ok), "#{path} answered #{response.status}"
      expect(text).to include(*expected), "#{path} lacks #{expected.inspect}"
    end
  end

  def expect_coach_view
    sign_in_as("coach")

    get "/admin/panel/checkins"
    expect(text).to include(client_name(:padel), client_name(:boxing))
    expect(text).not_to include(client_name(:gym_fat_loss))

    get "/admin/panel/messages"
    expect(text).to include(client_name(:gym), client_name(:padel))

    get "/admin/panel/clients"
    expect(text).to include(*%i[gym padel boxing hyrox trail].map { |key| client_name(key) })
  end

  def expect_assistant_view
    sign_in_as("assistant")

    get "/admin/panel/clients"

    expect(response).to have_http_status(:ok)
    expect(text).to include(client_name(:gym), client_name(:padel))
    expect(text).not_to include(client_name(:gym_fat_loss), client_name(:hyrox))
  end

  # The file and the calendar of a gym and of a trail client.
  def expect_client_files
    sign_in_as("owner")

    %i[gym trail].each do |key|
      link = CoachClient.find_by!(client: User.find_by!(email: Demo::Accounts.client_email(key)))
      get "/admin/panel/clients/#{link.id}"
      expect(response).to have_http_status(:ok)
      get "/admin/panel/clients/#{link.id}/calendar"
      expect(response).to have_http_status(:ok)
    end
  end
end

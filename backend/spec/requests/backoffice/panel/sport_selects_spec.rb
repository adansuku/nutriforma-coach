# frozen_string_literal: true

require "rails_helper"

# NUTRI-115: gym is the first sport of every sport select of the coach panel.
RSpec.describe "Coach panel sport selects", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }

  before { sign_in_coach(coach) }

  def first_sport(path, select)
    get path
    expect(response).to have_http_status(:ok), path

    Nokogiri::HTML(response.body).css("select[name='#{select}'] option").map { |option| option["value"] }.compact_blank.first
  end

  it "lists gym first", :aggregate_failures do
    block = create(:block, organization: organization, created_by: coach)
    create(:block, :global, sport: "padel") # the lists hide their filters when empty
    create(:exercise, sport: "padel")

    { "/admin/panel/library/exercises" => "sport",
      "/admin/panel/library/exercises/new" => "exercise[sport]",
      "/admin/panel/library/templates" => "sport",
      "/admin/panel/blocks?kind=training_session" => "sport",
      "/admin/panel/blocks/#{block.id}/edit" => "block[sport]",
      "/admin/panel/ai" => "brief[sport]" }.each do |path, select|
      expect(first_sport(path, select)).to eq("gym")
    end
  end
end

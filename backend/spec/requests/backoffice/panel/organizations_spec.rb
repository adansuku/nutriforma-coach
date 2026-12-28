# frozen_string_literal: true

require "rails_helper"

# Switching the active organization of the coach panel (NUTRI-073).
RSpec.describe "Coach panel organization switch", type: :request do
  let(:coach) { create(:user, :coach) }
  let(:first_org) { create(:organization, name: "Club Norte") }
  let(:second_org) { create(:organization, name: "Centro Sur") }

  before do
    create(:membership, :owner, organization: first_org, user: coach, created_at: 2.days.ago)
    create(:membership, organization: second_org, user: coach, created_at: 1.day.ago)
    sign_in_coach(coach)
  end

  def active_organization_name
    get "/admin/panel"
    Nokogiri::HTML(response.body).at_css("select[name='organization_id'] option[selected]").text
  end

  it "starts on the oldest membership" do
    expect(active_organization_name).to eq("Club Norte")
  end

  it "switches to another of the user's organizations from the real form" do
    post "/admin/panel/organization", params: { _method: "patch", organization_id: second_org.id }

    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to("/admin/panel")
    expect(active_organization_name).to eq("Centro Sur")
  end

  it "answers 404 for an organization the user does not belong to" do
    patch "/admin/panel/organization", params: { organization_id: create(:organization).id }

    expect(response).to have_http_status(:not_found)
    expect(active_organization_name).to eq("Club Norte")
  end

  it "falls back to the oldest membership when the active one is gone" do
    patch "/admin/panel/organization", params: { organization_id: second_org.id }
    Membership.find_by!(organization: second_org, user: coach).destroy!

    get "/admin/panel"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Club Norte")
    expect(response.body).not_to include("Centro Sur")
  end
end

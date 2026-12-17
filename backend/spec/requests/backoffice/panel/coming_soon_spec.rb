# frozen_string_literal: true

require "rails_helper"

# Coach nav sections not built yet (NUTRI-073): a «Próximamente» page each.
RSpec.describe "Coach panel «Próximamente» pages", type: :request do
  let(:coach) { create(:user, :coach) }

  before do
    create(:membership, :assistant, organization: create(:organization), user: coach)
    sign_in_coach(coach)
  end

  %w[messages ai].each do |section|
    it "renders the #{section} page" do
      get "/admin/panel/#{section}"

      expect(response).to have_http_status(:ok)
      title = I18n.t("backoffice.panel.nav.#{section}")
      expect(response.body).to include("<h1", title, I18n.t("backoffice.panel.coming_soon.sections.#{section}"))
      expect(response.body).to include(I18n.t("backoffice.panel.nav.coming_soon_tag"))
      expect(response.body).not_to include("NUTRI-")
      current = Nokogiri::HTML(response.body).css("a[aria-current='page']").map { |a| a["href"] }.uniq
      expect(current).to eq([ "/admin/panel/#{section}" ])
    end
  end

  # Built in NUTRI-053: /calendar is the client chooser, not a «Próximamente» page.
  it "serves /calendar as the calendar's client chooser" do
    get "/admin/panel/calendar"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t("backoffice.panel.calendar.chooser.subtitle", organization: Organization.last.name))
    expect(response.body).not_to include(I18n.t("backoffice.panel.nav.coming_soon_label", section: I18n.t("backoffice.panel.nav.calendar")))
  end

  # Built in NUTRI-051: the old section URL of the library redirects to it.
  it "sends /library to the exercise library instead of a «Próximamente» page" do
    get "/admin/panel/library"

    expect(response).to redirect_to("/admin/panel/library/exercises")
  end

  it "answers 404 for an unknown section" do
    get "/admin/panel/whatever"

    expect(response).to have_http_status(:not_found)
  end
end

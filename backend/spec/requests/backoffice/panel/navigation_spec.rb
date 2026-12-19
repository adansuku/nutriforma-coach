# frozen_string_literal: true

require "rails_helper"

# The shared backoffice shell (NUTRI-073): one layout, nav by who is signed in.
RSpec.describe "Backoffice navigation by role", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:coach) { create(:user, :coach, name: "Laura Gil") }
  let(:staff_labels) do
    %w[recipes foods exercises users organizations ai_review].map { |key| I18n.t("backoffice.rail.#{key}") }
  end
  let(:coach_sections) { %w[home clients calendar library blocks messages ai settings] }

  def page
    Nokogiri::HTML(response.body)
  end

  def nav_hrefs
    page.css("nav a").map { |a| a["href"] }.uniq
  end

  context "when signed in as a coach" do
    before do
      create(:membership, :owner, organization: organization, user: coach)
      sign_in_coach(coach)
      get "/admin/panel"
    end

    it "shows the coach nav: every section, none «Próximamente» any more (NUTRI-055)" do
      expect(nav_hrefs).to include(
        "/admin/panel", "/admin/panel/clients", "/admin/panel/settings",
        "/admin/panel/calendar", "/admin/panel/library/exercises", "/admin/panel/blocks",
        "/admin/panel/messages", "/admin/panel/ai"
      )
      coach_sections.each { |key| expect(response.body).to include(I18n.t("backoffice.panel.nav.#{key}")) }
      expect(response.body).not_to include(I18n.t("backoffice.panel.nav.coming_soon_tag"))
    end

    it "shows none of the staff items nor the staff search" do
      expect(nav_hrefs).not_to include("/admin/recipes", "/admin/users", "/admin/organizations", "/admin/ai_review")
      expect(response.body).not_to include("backoffice-search")
      staff_labels.each { |label| expect(page.css("nav").text).not_to include(label) }
    end

    it "shows the coach's name, role and organization, and a sign-out button" do
      expect(response.body).to include("Laura Gil", I18n.t("organizations.roles.owner"), "Club Norte")
      expect(page.css("form[action='/admin/sign_out'] input[name='_method'][value='delete']")).to be_present
    end

    it "marks the current section" do
      expect(page.css("a[aria-current='page']").map { |a| a["href"] }.uniq).to eq([ "/admin/panel" ])
    end

    it "keeps «Biblioteca» current on every library tab (NUTRI-052, NUTRI-114)" do
      %w[/admin/panel/library/exercises /admin/panel/library/recipes /admin/panel/library/templates].each do |path|
        get path
        current = page.css("nav a[aria-current='page']").map { |a| a["href"] }
        expect(current).to include("/admin/panel/library/exercises"), path
      end
    end

    it "labels the icon-only links for the narrow sidebar" do
      link = page.at_css("nav a[href='/admin/panel/clients'][title]")
      expect(link["aria-label"]).to eq(I18n.t("backoffice.panel.nav.clients"))
      messages = page.at_css("nav a[href='/admin/panel/messages'][title]")
      expect(messages["title"]).to eq(I18n.t("backoffice.panel.nav.messages"))
      ai = page.at_css("nav a[href='/admin/panel/ai'][title]")
      # Built in NUTRI-053 (calendar) and NUTRI-055 (AI): no longer «Próximamente»
      expect(ai["title"]).to eq(I18n.t("backoffice.panel.nav.ai"))
      calendar = page.at_css("nav a[href='/admin/panel/calendar'][title]")
      expect(calendar["title"]).to eq(I18n.t("backoffice.panel.nav.calendar"))
    end

    it "renders the mobile menu wired to Stimulus with its ARIA state" do
      button = page.at_css("button[aria-controls='backoffice-menu']")
      expect(button["aria-expanded"]).to eq("false")
      expect(button["data-action"]).to eq("menu#toggle")
      expect(page.at_css("#backoffice-menu[hidden][data-menu-target='panel']")).to be_present
    end

    it "has no organization switcher with a single membership" do
      expect(page.css("select[name='organization_id']")).to be_empty
    end
  end

  context "when the coach belongs to several organizations" do
    before do
      create(:membership, :owner, organization: organization, user: coach)
      create(:membership, organization: create(:organization, name: "Centro Sur"), user: coach)
      sign_in_coach(coach)
      get "/admin/panel"
    end

    it "shows the switcher with their organizations, the active one selected" do
      selects = page.css("form[action='/admin/panel/organization'] select[name='organization_id']")
      expect(selects).to be_present
      expect(selects.first.css("option").map(&:text)).to eq([ "Club Norte", "Centro Sur" ])
      expect(selects.first.at_css("option[selected]").text).to eq("Club Norte")
      expect(page.at_css("form[action='/admin/panel/organization'][data-controller='auto-submit']")).to be_present
    end
  end

  context "when signed in as staff" do
    before do
      sign_in create(:admin), scope: :admin
      get "/admin"
    end

    it "keeps the staff nav and search, without coach sections" do
      expect(nav_hrefs).to include("/admin", "/admin/recipes", "/admin/foods", "/admin/exercises",
                                   "/admin/users", "/admin/organizations", "/admin/ai_review")
      expect(response.body).to include("backoffice-search")
      expect(nav_hrefs.grep(%r{/admin/panel})).to be_empty
      expect(page.css("select[name='organization_id']")).to be_empty
    end

    it "renders the same responsive shell" do
      expect(page.at_css("button[aria-controls='backoffice-menu'][aria-expanded='false']")).to be_present
      expect(page.at_css("nav a[href='/admin/recipes'][title='#{I18n.t('backoffice.rail.recipes')}']")).to be_present
    end
  end

  it "loads Stimulus through the import map" do
    sign_in create(:admin), scope: :admin
    get "/admin"

    expect(response.body).to include('"@hotwired/stimulus"', '"controllers/menu_controller"',
                                      '"controllers/auto_submit_controller"')
  end
end

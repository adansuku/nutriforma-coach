# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice users", type: :request do
  let(:target_user) { create(:user, subscription: "free") }

  describe "GET /admin/users/:id" do
    it "shows the profile's sport by its i18n name (NUTRI-049)" do
      create(:profile, user: target_user, sport: "boxing")
      sign_in create(:admin, role: "operator"), scope: :admin

      get "/admin/users/#{target_user.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Boxeo")
    end

    it "shows the food aversions, escaped, of an athlete without a coach (NUTRI-041)" do
      create(:profile, user: target_user, food_aversions: "Sin hígado\nni <b>coliflor</b>")
      sign_in create(:admin, role: "operator"), scope: :admin

      get "/admin/users/#{target_user.id}"

      expect(response.body).to include("Alimentos que no le gustan")
      expect(Nokogiri::HTML(response.body).at_css("#profile-food-aversions").text)
        .to eq("Sin hígado\nni <b>coliflor</b>")
    end

    it "shows the secondary goal, escaped, or a placeholder (NUTRI-042)" do
      create(:profile, user: target_user, secondary_goal: "10k <b>rápido</b>")
      sign_in create(:admin, role: "operator"), scope: :admin

      get "/admin/users/#{target_user.id}"

      page = Nokogiri::HTML(response.body)
      expect(page.at_css("#profile-secondary-goal").text).to eq("10k <b>rápido</b>")
      target_user.profile.update!(secondary_goal: nil)
      get "/admin/users/#{target_user.id}"
      expect(Nokogiri::HTML(response.body).at_css("#profile-secondary-goal").text)
        .to eq(I18n.t("backoffice.shared.none"))
    end

    it "shows a placeholder when there are no food aversions (NUTRI-041)" do
      create(:profile, user: target_user)
      sign_in create(:admin, role: "operator"), scope: :admin

      get "/admin/users/#{target_user.id}"

      expect(Nokogiri::HTML(response.body).at_css("#profile-food-aversions").text)
        .to eq(I18n.t("backoffice.shared.none"))
    end
  end

  describe "GET /admin/users/:id coach link and formats (NUTRI-104)" do
    before { sign_in create(:admin, role: "operator"), scope: :admin }

    def page
      Nokogiri::HTML(response.body)
    end

    def coach_card
      page.at_css("[aria-labelledby=coach-link-title]")
    end

    it "shows the active coach link: organization, coach, status and since when" do
      organization = create(:organization, name: "Estudio Trail")
      coach = create(:user, :coach, name: "Marta Vidal")
      create(:coach_client, :active, organization: organization, coach: coach, client: target_user,
                                     accepted_at: Time.zone.local(2026, 12, 5, 10))

      get "/admin/users/#{target_user.id}"

      expect(coach_card.text).to include("Estudio Trail", "Marta Vidal",
                                         I18n.t("backoffice.panel.common.status.active"), "5 de diciembre de 2026")
      expect(coach_card.at_css("a[href='/admin/organizations/#{organization.id}']")).to be_present
    end

    it "shows an empty state without an active link" do
      create(:coach_client, :archived, client: target_user)

      get "/admin/users/#{target_user.id}"

      expect(coach_card.text).to include(I18n.t("backoffice.users.show.coach.empty"))
    end

    it "writes check-in weights with a decimal comma, here and on the home" do
      create(:checkin, user: target_user, weight: 81.1)

      get "/admin/users/#{target_user.id}"
      expect(response.body).to include("81,1 kg")
      expect(response.body).not_to include("81.1 kg")

      get "/admin"
      expect(response.body).to include("81,1 kg")
      expect(response.body).not_to include("81.1 kg")
    end

    it "ends the tab title in the brand, once" do
      get "/admin/users/#{target_user.id}"

      expect(page.at_css("title").text).to eq("#{target_user.name} · Nutriforma")
    end

    it "adds the brand to titles that lack it" do
      get "/admin/search"

      expect(page.at_css("title").text).to eq("Buscar · Nutriforma")
    end
  end

  # NUTRI-104: the coach card crosses organizations, so the page stays staff-only.
  describe "GET /admin/users/:id as a non-staff visitor" do
    let(:organization) { create(:organization) }
    let(:coach) { create(:user, :coach) }

    before { create(:coach_client, :active, organization: organization, coach: coach, client: target_user) }

    %w[owner coach assistant].each do |role|
      it "sends the organization #{role} back to the panel without the card" do
        create(:membership, role: role, organization: organization, user: coach)
        sign_in_coach(coach)

        get "/admin/users/#{target_user.id}"

        expect(response).to redirect_to("/admin/panel")
        expect(response.body).not_to include("coach-link-title", target_user.email)
      end
    end

    it "sends anonymous visitors to the login" do
      get "/admin/users/#{target_user.id}"

      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "PATCH /admin/users/:id/subscription" do
    it "lets a superadmin change the subscription" do
      admin = create(:admin, role: "superadmin")
      sign_in admin, scope: :admin

      patch "/admin/users/#{target_user.id}/subscription", params: { user: { subscription: "pro" } }

      expect(response).to redirect_to("/admin/users/#{target_user.id}")
      expect(target_user.reload.subscription).to eq("pro")
    end

    it "does not let an operator change the subscription" do
      admin = create(:admin, role: "operator")
      sign_in admin, scope: :admin

      patch "/admin/users/#{target_user.id}/subscription", params: { user: { subscription: "pro" } }

      expect(response).to redirect_to("/admin")
      expect(target_user.reload.subscription).to eq("free")
    end
  end
end

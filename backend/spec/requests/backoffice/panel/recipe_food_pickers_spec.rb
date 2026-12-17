# frozen_string_literal: true

require "rails_helper"

# Food picker of the coach panel recipe form (NUTRI-052): server-rendered
# Turbo Frame results, each with the ingredient row to insert. Only what the
# organization can reach: published global foods and its own (drafts too),
# the same reach Library::ReplaceIngredients accepts.
RSpec.describe "Coach panel recipe food picker", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:url) { "/admin/panel/library/recipes/picker/foods" }

  def page
    Nokogiri::HTML(response.body)
  end

  def result_names
    page.css("turbo-frame#recipe_food_picker_results [data-picker-result]").pluck("data-name")
  end

  describe "GET /admin/panel/library/recipes/picker/foods" do
    let!(:oats) { create(:food, name: "Copos de avena", kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7) }
    let!(:own_draft) do
      create(:food, :private_item, organization: organization, status: "draft", name: "Avena tostada casera",
                    allergens: %w[gluten])
    end

    before do
      create(:food, name: "Arroz")
      create(:food, status: "draft", name: "Avena global borrador")
      create(:food, :private_item, name: "Avena de otro club")
    end

    it "lists the published global foods and the organization's own, each with the ingredient row template" do
      sign_in_coach(coach)
      get url, headers: { "Turbo-Frame" => "recipe_food_picker_results" }

      expect(response).to have_http_status(:ok)
      expect(result_names).to eq([ "Arroz", "Avena tostada casera", "Copos de avena" ])
      expect(response.body).not_to include("Avena global borrador", "Avena de otro club")
      # No layout around the frame.
      expect(page.css("nav")).to be_empty

      result = page.at_css("[data-picker-result][data-name='Copos de avena']")
      expect(result.at_css("button[data-action='recipe-ingredients#add']")).to be_present
      expect(result.text).to include("380 kcal", I18n.t("backoffice.panel.library.recipes.picker.global"))
      template = Nokogiri::HTML(result.at_css("template[data-picker-template]").inner_html)
      row = template.at_css("li[data-row]")
      expect(row.at_css("input[type=hidden][name='recipe[foods][][food_id]']")["value"]).to eq(oats.id)
      expect(row.at_css("input[name='recipe[foods][][quantity_g]']")["value"]).to eq("100")
      expect(row.at_css("input[name='recipe[foods][][note]']")).to be_present

      own = page.at_css("[data-picker-result][data-name='Avena tostada casera']")
      expect(own.text).to include(I18n.t("backoffice.panel.library.recipes.picker.own"),
                                  I18n.t("backoffice.panel.library.recipes.picker.draft"), "Gluten")
    end

    it "searches by name, accent-insensitively, for any member" do
      sign_in_coach(assistant)
      get url, params: { q: "AVENA" }

      expect(result_names).to eq([ "Avena tostada casera", "Copos de avena" ])
    end

    it "says when nothing matches" do
      sign_in_coach(coach)
      get url, params: { q: "quinoa" }

      expect(result_names).to be_empty
      expect(response.body).to include(I18n.t("backoffice.panel.library.recipes.picker.no_results", query: "quinoa"))
    end

    it "returns at most 30 results and says so" do
      create_list(:food, 30)
      sign_in_coach(coach)
      get url

      expect(result_names.size).to eq(30)
      expect(response.body).to include(I18n.t("backoffice.panel.library.recipes.picker.limit", count: 30))
    end
  end

  it "redirects to the sign-in page without a coach session" do
    get url

    expect(response).to redirect_to("/admin/sign_in")
  end
end

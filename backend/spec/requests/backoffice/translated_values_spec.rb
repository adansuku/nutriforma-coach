# frozen_string_literal: true

require "rails_helper"

# NUTRI-071: the backoffice shows closed values (profile, subscription, tags,
# muscle groups, food source) in Spanish, never the stored English key.
# Assertions read the rendered text (Nokogiri), not attributes, so option
# values, CSS classes or URLs holding the keys don't count.
RSpec.describe "Backoffice translated values", type: :request do
  let(:admin) { create(:admin, role: "superadmin") }

  before { sign_in admin, scope: :admin }

  def page
    Nokogiri::HTML(response.body)
  end

  def main_text
    page.at_css("main").text
  end

  def texts(selector)
    page.css(selector).map { |node| node.text.strip }
  end

  def raw_words(text, *keys)
    keys.select { |key| text.match?(/\b#{Regexp.escape(key)}\b/) }
  end

  describe "GET /admin/users/:id" do
    let(:user) { create(:user, subscription: "free") }

    before do
      create(:profile, user: user, goal: "performance", sport: "trail", level: "intermediate", equipment: "gym")
      get "/admin/users/#{user.id}"
    end

    it "shows the profile's goal, sport, level and equipment in Spanish" do
      expect(texts("dl dd")).to include("Rendimiento", "Trail", "Intermedio", "Gimnasio")
      expect(raw_words(page.at_css("dl").text, "performance", "trail", "intermediate", "gym")).to be_empty
    end

    it "shows the subscription badge in Spanish" do
      expect(texts("header span.uppercase")).to include("Gratis")
      expect(raw_words(page.at_css("header").text, "free")).to be_empty
    end
  end

  it "shows the profile's other goals with the athlete app's wording" do
    user = create(:user)
    create(:profile, user: user, goal: "lose_fat", level: "advanced", equipment: "home")

    get "/admin/users/#{user.id}"

    expect(texts("dl dd")).to include("Perder grasa", "Avanzado", "Casa")
  end

  it "shows the subscription badge in Spanish on the users list and the dashboard" do
    create(:user, name: "Ana", subscription: "free")

    get "/admin/users"
    expect(texts("td span.uppercase")).to include("Gratis")
    expect(raw_words(main_text, "free")).to be_empty

    get "/admin"
    expect(main_text).to include("Gratis")
    expect(raw_words(main_text, "free")).to be_empty
  end

  describe "GET /admin/recipes" do
    it "shows the recipe tags in Spanish" do
      create(:recipe, name: "Kéfir con avena", tags: %w[vegetarian high_fiber fermented])

      get "/admin/recipes"

      expect(main_text).to include("Vegetariano", "Alta fibra", "Fermentado")
      expect(raw_words(main_text, "vegetarian", "high_fiber", "fermented")).to be_empty
    end
  end

  describe "GET /admin/recipes/:id/edit" do
    let(:recipe) { create(:recipe, tags: %w[vegetarian mi_etiqueta]) }

    before { get "/admin/recipes/#{recipe.id}/edit" }

    it "offers every known tag as a checkbox with its Spanish label" do
      labels = texts("label.chip-check")
      expect(labels).to include("Vegetariano", "Vegano", "Sin gluten", "Sin lactosa", "Fermentado",
                                "Prebiótico", "Alta fibra", "Variedad vegetal", "Polifenoles")
      expect(labels & Recipe::TAGS).to be_empty
    end

    it "ticks the saved tags and keeps an unknown one with its raw label" do
      checked = page.css("input[type=checkbox][name='recipe[tags][]'][checked]").map { |input| input["value"] }
      expect(checked).to contain_exactly("vegetarian", "mi_etiqueta")
      expect(texts("label.chip-check")).to include("mi_etiqueta")
    end

    it "sends a hidden blank so unticking every tag clears them" do
      expect(page.css("input[type=hidden][name='recipe[tags][]'][value='']")).to be_present
    end
  end

  describe "recipe tags submit" do
    it "saves the checked tags as their English keys, dropping the hidden blank" do
      post "/admin/recipes", params: { recipe: {
        name: "Tags check", base_servings: 1, status: "draft", tags: [ "", "vegetarian", "high_fiber" ]
      } }

      expect(Recipe.find_by!(name: "Tags check").tags).to eq(%w[vegetarian high_fiber])
    end

    it "keeps an unknown tag that stays ticked" do
      recipe = create(:recipe, tags: %w[vegetarian mi_etiqueta])

      patch "/admin/recipes/#{recipe.id}", params: { recipe: { tags: [ "", "mi_etiqueta" ] } }

      expect(recipe.reload.tags).to eq(%w[mi_etiqueta])
    end

    it "clears the tags when every checkbox is unticked" do
      recipe = create(:recipe, tags: %w[vegetarian fermented])

      patch "/admin/recipes/#{recipe.id}", params: { recipe: { tags: [ "" ] } }

      expect(recipe.reload.tags).to eq([])
    end
  end

  describe "GET /admin/exercises" do
    it "shows the muscle group, level and equipment chips in Spanish" do
      create(:exercise, name: "Thrusters", sport: "strength", muscle_group: "full_body", level: "beginner",
                        equipment: "gym")

      get "/admin/exercises"

      expect(texts("h3 + div span")).to include("Cuerpo completo", "Principiante", "Gimnasio")
      expect(raw_words(main_text, "full_body", "beginner", "gym")).to be_empty
    end

    it "shows a muscle group outside the vocabulary as typed" do
      create(:exercise, muscle_group: "empuje")

      get "/admin/exercises"

      expect(texts("h3 + div span")).to include("empuje")
    end
  end

  describe "GET /admin/exercises/:id/edit" do
    def muscle_group_options
      page.css("select[name='exercise[muscle_group]'] option")
    end

    it "offers the muscle groups in Spanish and selects the saved one" do
      exercise = create(:exercise, muscle_group: "legs")

      get "/admin/exercises/#{exercise.id}/edit"

      labels = muscle_group_options.map { |option| option.text.strip }
      expect(labels).to include("Pierna", "Pecho", "Espalda", "Hombro", "Brazos", "Core", "Cuerpo completo")
      expect(labels & Exercise::MUSCLE_GROUPS).to be_empty
      expect(muscle_group_options.find { |option| option["selected"] }&.[]("value")).to eq("legs")
    end

    it "keeps an unknown saved muscle group selectable (regression)" do
      exercise = create(:exercise, muscle_group: "empuje")

      get "/admin/exercises/#{exercise.id}/edit"

      selected = muscle_group_options.find { |option| option["selected"] }
      expect([ selected&.[]("value"), selected&.text ]).to eq(%w[empuje empuje])
    end
  end

  describe "exercise muscle group submit" do
    it "saves the selected muscle group as its English key" do
      post "/admin/exercises", params: { exercise: {
        name: "Zancada", type: "strength", sport: "strength", status: "draft", muscle_group: "legs"
      } }

      expect(Exercise.find_by!(name: "Zancada").muscle_group).to eq("legs")
    end

    it "updates the muscle group" do
      exercise = create(:exercise, muscle_group: "empuje")

      patch "/admin/exercises/#{exercise.id}", params: { exercise: { muscle_group: "full_body" } }

      expect(exercise.reload.muscle_group).to eq("full_body")
    end
  end

  describe "GET /admin/foods" do
    it "shows the food source in Spanish" do
      create(:food, name: "Hummus casero", source: "own")
      create(:food, name: "Yogur", source: "off")

      get "/admin/foods"

      expect(texts("td span")).to include("Propia", "Open Food Facts")
      expect(raw_words(main_text, "OWN", "own", "OFF", "off")).to be_empty
    end
  end
end

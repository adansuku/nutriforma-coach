# frozen_string_literal: true

require "rails_helper"

# Coach panel recipe library (NUTRI-052): list with search and filters,
# create/edit own recipes with their ingredients (macros computed by the
# backend), duplicate, delete and favourites, over the API's domain code
# (Library::*, LibraryItemPolicy). Scope first (another organization's
# recipe or a global draft → 404), then authorize (→ 403).
RSpec.describe "Coach panel recipe library", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_organization) { create(:organization) }

  let(:base) { "/admin/panel/library/recipes" }

  # Render 404s as production does: the test env's detailed error page
  # quotes the spec's own source, which would hide a real leak.
  around do |example|
    config = Rails.application.env_config
    previous = config["action_dispatch.show_detailed_exceptions"]
    config["action_dispatch.show_detailed_exceptions"] = false
    example.run
  ensure
    config["action_dispatch.show_detailed_exceptions"] = previous
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def list_names
    page.css("turbo-frame#library_list li").map { |li| li.at_css(".library-row-name").text.squish }
  end

  def own_recipe(creator: coach, **attributes)
    create(:recipe, :private_item, organization: organization, created_by: creator, **attributes)
  end

  def with_food(recipe, allergens: [], quantity_g: 100)
    create(:recipe_food, recipe: recipe, food: create(:food, allergens: allergens), quantity_g: quantity_g)
    recipe
  end

  def t(key, **options)
    I18n.t("backoffice.panel.library.#{key}", **options)
  end

  def ingredient_ids
    page.css("li[data-row] input[name='recipe[foods][][food_id]']").pluck("value")
  end

  describe "GET /admin/panel/library/recipes" do
    let!(:oats) do
      with_food(create(:recipe, name: "Avena con leche", tags: %w[vegetarian breakfast], kcal: 350, protein: 12,
                                carbs: 40, fat: 12), allergens: %w[lactosa])
    end
    let!(:chicken) do
      create(:recipe, name: "Pollo con arroz", tags: %w[lunch dinner], kcal: 600, protein: 45,
                      image_url: "https://img.test/pollo.jpg", image_origin: "stock")
    end
    let!(:toast) do
      with_food(own_recipe(name: "Tostada de huevo", tags: %w[vegetarian], kcal: 300, protein: 18),
                allergens: %w[huevo gluten])
    end
    let!(:salad) do
      own_recipe(name: "Ensalada vegana", status: "draft", tags: %w[vegan vegetarian gluten_free], kcal: 250, protein: 8)
    end

    before do
      create(:recipe, :draft, name: "Borrador global")
      create(:recipe, :private_item, organization: other_organization, name: "Receta del otro club")
    end

    it "lists the published global catalog plus the organization's own recipes, by name" do
      sign_in_coach(coach)
      get base

      expect(response).to have_http_status(:ok)
      expect(list_names).to eq([ "Avena con leche", "Ensalada vegana", "Pollo con arroz", "Tostada de huevo" ])
      expect(response.body).not_to include("Borrador global", "Receta del otro club")
      expect(page.at_css("h1").text).to eq(t("title"))
      expect(response.body).to include(t("recipes.list.count", count: 4))
    end

    it "shows kcal and macros per serving, allergen and diet chips, origin and draft chips" do
      sign_in_coach(coach)
      get base

      oats_row = page.at_css("li#recipe_#{oats.id}")
      expect(oats_row.at_css(".library-macros").text.squish).to start_with("350 kcal · P 12 g · C 40 g · G 12 g")
      expect(oats_row.css(".library-tag-allergen").map(&:text)).to eq([ "Lactosa" ])
      expect(oats_row.css(".library-tag-diet").map(&:text)).to eq([ "Vegetariano" ])
      expect(oats_row.text).to include(t("list.global"))
      expect(oats_row.at_css("a[href$='/edit']")).to be_nil
      expect(oats_row.at_css("form[action='#{base}/#{oats.id}/duplicate']")).to be_present

      toast_row = page.at_css("li#recipe_#{toast.id}")
      expect(toast_row.css(".library-tag-allergen").map(&:text)).to eq([ "Gluten", "Huevo" ])
      expect(toast_row.text).to include(t("recipes.list.own"))
      expect(toast_row.at_css("a[href='#{base}/#{toast.id}/edit']")).to be_present

      salad_row = page.at_css("li#recipe_#{salad.id}")
      expect(salad_row.text).to include(I18n.t("backoffice.shared.status.draft"))
      expect(salad_row.css(".library-tag-diet").map(&:text)).to eq(%w[Vegetariano Vegano Sin\ gluten])
    end

    it "shows the photo when there is one and the brand monogram otherwise" do
      sign_in_coach(coach)
      get base

      expect(page.at_css("li#recipe_#{chicken.id} img")["src"]).to eq("https://img.test/pollo.jpg")
      expect(page.at_css("li#recipe_#{oats.id} img")).to be_nil
      expect(page.at_css("li#recipe_#{oats.id} span[aria-hidden=true]").text).to eq("AC")
    end

    it "renders the tabs, the search box with the / shortcut and every filter" do
      sign_in_coach(coach)
      get base

      tabs = page.css("nav[aria-label='#{t('tabs.label')}'] a")
      expect(tabs.map { |a| [ a.text, a["href"], a["aria-current"] ] })
        .to eq([ [ t("tabs.exercises"), "/admin/panel/library/exercises", nil ], [ t("tabs.recipes"), base, "page" ],
                 [ t("tabs.templates"), "/admin/panel/library/templates", nil ] ])
      search = page.at_css("input#library-search")
      expect(search["data-controller"]).to eq("hotkey")
      expect(search["data-action"]).to include("keydown@window->hotkey#focus", "input->filter-form#debouncedSubmit")
      expect(page.at_css("form[role=search]")["data-turbo-frame"]).to eq("library_list")
      %w[meal_type origin status].each { |key| expect(page.at_css("select[name='#{key}']")).to be_present, key }
      expect(page.css("select[name=meal_type] option").map { |o| o["value"] }).to eq([ "", *Meal::TYPES ])
      expect(page.css("input[type=checkbox][name='tags[]']").pluck("value")).to eq(Profile::DIET_PREFS)
      expect(page.css("input[type=checkbox][name='exclude_allergens[]']").pluck("value")).to eq(Profile::ALLERGIES)
      %w[kcal_min kcal_max protein_min].each { |key| expect(page.at_css("input[type=number][name=#{key}]")).to be_present, key }
      expect(page.at_css("input[type=checkbox][name=favorites]")).to be_present
    end

    it "searches by name, accent-insensitively" do
      sign_in_coach(coach)
      get base, params: { q: "POLLO" }

      expect(list_names).to eq([ "Pollo con arroz" ])
      expect(page.at_css("input#library-search")["value"]).to eq("POLLO")
    end

    it "filters by diet, allergens, kcal, protein, franja, origin and status" do
      sign_in_coach(coach)

      {
        { tags: %w[vegetarian] } => [ "Avena con leche", "Ensalada vegana", "Tostada de huevo" ],
        { tags: %w[vegan gluten_free] } => [ "Ensalada vegana" ],
        { exclude_allergens: %w[lactosa] } => [ "Ensalada vegana", "Pollo con arroz", "Tostada de huevo" ],
        { exclude_allergens: %w[huevo lactosa] } => [ "Ensalada vegana", "Pollo con arroz" ],
        { kcal_min: "320" } => [ "Avena con leche", "Pollo con arroz" ],
        { kcal_max: "320" } => [ "Ensalada vegana", "Tostada de huevo" ],
        { kcal_min: "260", kcal_max: "400" } => [ "Avena con leche", "Tostada de huevo" ],
        { protein_min: "15" } => [ "Pollo con arroz", "Tostada de huevo" ],
        # A recipe without any meal tag fits every franja.
        { meal_type: "breakfast" } => [ "Avena con leche", "Ensalada vegana", "Tostada de huevo" ],
        { meal_type: "dinner" } => [ "Ensalada vegana", "Pollo con arroz", "Tostada de huevo" ],
        { origin: "organization" } => [ "Ensalada vegana", "Tostada de huevo" ],
        { origin: "global" } => [ "Avena con leche", "Pollo con arroz" ],
        { status: "draft" } => [ "Ensalada vegana" ],
        { tags: %w[vegetarian], exclude_allergens: %w[huevo], meal_type: "breakfast" } => [ "Avena con leche", "Ensalada vegana" ]
      }.each do |params, names|
        get base, params: params
        expect(list_names).to eq(names), "filters #{params.inspect}"
      end
      expect(page.at_css("select[name=meal_type] option[selected]")["value"]).to eq("breakfast")
      expect(page.css("input[name='tags[]'][checked]").pluck("value")).to eq(%w[vegetarian])
      expect(page.css("input[name='exclude_allergens[]'][checked]").pluck("value")).to eq(%w[huevo])
    end

    it "keeps the macro bounds in their inputs and ignores an unknown franja" do
      sign_in_coach(coach)
      get base, params: { kcal_min: "260", protein_min: "10", meal_type: "brunch" }

      expect(page.at_css("input[name=kcal_min]")["value"]).to eq("260")
      expect(page.at_css("input[name=protein_min]")["value"]).to eq("10")
      expect(list_names).to eq([ "Avena con leche", "Pollo con arroz", "Tostada de huevo" ])
      expect(page.at_css("turbo-frame#library_list a[href='#{base}']")).to be_present
    end

    it "filters by the user's favourites" do
      Library::Favorites.add(coach, chicken)
      Library::Favorites.add(other_coach, oats)
      sign_in_coach(coach)
      get base, params: { favorites: "true" }

      expect(list_names).to eq([ "Pollo con arroz" ])
      expect(page.at_css("input[name=favorites][checked]")).to be_present
    end

    it "answers a Turbo Frame request with only the list" do
      sign_in_coach(coach)
      get base, params: { q: "tostada" }, headers: { "Turbo-Frame" => "library_list" }

      expect(response).to have_http_status(:ok)
      expect(list_names).to eq([ "Tostada de huevo" ])
      # The frame layout: no app shell (sidebar) around it.
      expect(page.css("a[href='/admin/panel/clients']")).to be_empty
    end

    it "shows a no-results message with the query and a way to clear the filters" do
      sign_in_coach(coach)
      get base, params: { q: "inexistente" }

      expect(list_names).to be_empty
      expect(response.body).to include(t("recipes.list.no_results_query", query: "inexistente"), t("filters.clear"))
    end

    it "shows the favourite state of each row as a pressed toggle" do
      Library::Favorites.add(coach, oats)
      sign_in_coach(coach)
      get base

      expect(page.at_css("#favorite_recipe_#{oats.id} button")["aria-pressed"]).to eq("true")
      expect(page.at_css("#favorite_recipe_#{oats.id} input[name=_method]")["value"]).to eq("delete")
      expect(page.at_css("#favorite_recipe_#{chicken.id} button")["aria-pressed"]).to eq("false")
    end

    it "shows «Nueva receta» to every library editor and keeps the assistant off published own recipes" do
      [ owner, coach, assistant ].each do |user|
        sign_in_coach(user)
        get base
        expect(page.css("a[href='#{base}/new']")).to be_present
      end

      expect(page.at_css("li#recipe_#{toast.id} a[href$='/edit']")).to be_nil
      expect(page.at_css("li#recipe_#{toast.id} form[action$='/duplicate']")).to be_present
      expect(page.at_css("li#recipe_#{salad.id} a[href$='/edit']")).to be_present
    end

    it "keeps «Biblioteca» active in the nav" do
      sign_in_coach(coach)
      get base

      expect(page.css("a[aria-current='page']").map { |a| a["href"] }).to include("/admin/panel/library/exercises", base)
    end
  end

  describe "GET /admin/panel/library/recipes with an empty library" do
    it "shows the empty state with the call to action" do
      sign_in_coach(coach)
      get base

      expect(response.body).to include(t("recipes.empty.title"), t("recipes.empty.body"))
      expect(page.css("turbo-frame#library_list a[href='#{base}/new']")).to be_present
      expect(page.at_css("input#library-search")).to be_nil
    end
  end

  describe "GET /admin/panel/library/recipes/new" do
    it "renders the form: ingredients with the food picker, tag groups and the status control for a coach" do
      sign_in_coach(coach)
      get "#{base}/new"

      expect(response).to have_http_status(:ok)
      form = page.at_css("form[action='#{base}']")
      expect(form["data-controller"]).to include("recipe-ingredients", "library-image-preview")
      expect(form["data-recipe-ingredients-picker-url-value"]).to eq("#{base}/picker/foods")
      expect(form.at_css("input[name='recipe[name]']")).to be_present
      expect(form.at_css("input[name='recipe[base_servings]']")["value"]).to eq("1")
      expect(form.at_css("textarea[name='recipe[instructions]']")).to be_present
      expect(form.at_css("input[type=hidden][name='recipe[foods][]'][value='']")).to be_present
      expect(form.at_css("turbo-frame#recipe_food_picker_results")["src"]).to eq("#{base}/picker/foods")
      expect(form.at_css("#recipe-food-search")["name"]).to be_nil
      expect(form.css("input[name='recipe[tags][]'][type=checkbox]").pluck("value")).to match_array(Recipe::TAGS)
      expect(form.at_css("select[name='recipe[status]']")).to be_present
      expect(response.body).to include(t("recipes.form.macros.hint_new"), t("recipes.form.ingredients.empty"))
    end

    it "hides the status control from an assistant (their recipes stay drafts)" do
      sign_in_coach(assistant)
      get "#{base}/new"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='recipe[status]']")).to be_nil
      expect(response.body).to include(t("recipes.form.status_locked_draft"))
    end
  end

  describe "POST /admin/panel/library/recipes" do
    let(:oats) do
      create(:food, name: "Copos de avena", kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7, fiber_100g: 10)
    end
    let(:milk) do
      create(:food, :private_item, organization: organization, name: "Leche de la casa", kcal_100g: 50,
                                   protein_100g: 3.4, carbs_100g: 4.8, fat_100g: 1.8, fiber_100g: 0)
    end
    let(:attributes) do
      { name: "Porridge", base_servings: "2", instructions: "Cocer la avena en la leche.",
        tags: [ "", "vegetarian", "breakfast", "prebiotic" ], image_url: "https://img.test/porridge.jpg",
        status: "published",
        foods: [ "", { food_id: oats.id, quantity_g: "80", note: "en copos" },
                 { food_id: milk.id, quantity_g: "200", note: "" } ] }
    end

    it "creates an own recipe with its ingredients and the macros computed from them" do
      sign_in_coach(coach)

      expect { post base, params: { recipe: attributes } }.to change(Recipe, :count).by(1)

      recipe = Recipe.find_by!(name: "Porridge")
      expect(recipe).to have_attributes(organization: organization, created_by: coach, status: "published",
                                        base_servings: 2, tags: %w[vegetarian breakfast prebiotic],
                                        image_origin: "own", kcal: 202, protein: 8.6, carbs: 28.8, fat: 4.6,
                                        fiber_g: 4.0)
      rows = recipe.recipe_foods.order(:created_at, :id)
      expect(rows.map { |row| [ row.food_id, row.quantity_g, row.note ] })
        .to eq([ [ oats.id, 80.0, "en copos" ], [ milk.id, 200.0, "" ] ])
      expect(response).to redirect_to(base)
      follow_redirect!
      expect(response.body).to include(t("flash.created", name: "Porridge"))
    end

    it "creates a recipe without ingredients (empty list): macros are zero" do
      sign_in_coach(coach)
      post base, params: { recipe: attributes.merge(foods: [ "" ]) }

      recipe = Recipe.find_by!(name: "Porridge")
      expect(recipe.recipe_foods).to be_empty
      expect(recipe.kcal).to eq(0)
    end

    it "creates a draft for an assistant that sends no status" do
      sign_in_coach(assistant)
      post base, params: { recipe: attributes.except(:status) }

      expect(Recipe.find_by!(name: "Porridge").status).to eq("draft")
    end

    it "is 403 for an assistant forcing a published status, and creates nothing" do
      sign_in_coach(assistant)

      expect { post base, params: { recipe: attributes } }.not_to change(Recipe, :count)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))
    end

    it "re-renders the form (422) with errors and the submitted rows, dropping foods out of the library" do
      foreign = create(:food, :private_item, organization: other_organization, name: "Alimento ajeno")
      sign_in_coach(coach)

      expect do
        post base, params: { recipe: attributes.merge(name: "", image_url: "http://inseguro.test/x.jpg",
                                                      foods: [ "", { food_id: oats.id, quantity_g: "80", note: "en copos" },
                                                               { food_id: foreign.id, quantity_g: "10", note: "" } ]) }
      end.not_to change(Recipe, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#recipe-errors")).to be_present
      expect(page.at_css("input[name='recipe[name]']")["aria-invalid"]).to eq("true")
      expect(page.at_css("#recipe-name-error")).to be_present
      expect(page.at_css("#recipe-image_url-error")).to be_present
      expect(ingredient_ids).to eq([ oats.id ])
      row = page.at_css("li[data-row]")
      expect(row.at_css("input[name='recipe[foods][][quantity_g]']")["value"]).to eq("80")
      expect(row.at_css("input[name='recipe[foods][][note]']")["value"]).to eq("en copos")
      expect(response.body).not_to include("Alimento ajeno")
      expect(page.css("input[name='recipe[tags][]'][checked]").pluck("value")).to contain_exactly("vegetarian", "breakfast", "prebiotic")
    end

    it "is 422 with an ingredients error for a food out of the organization's library" do
      foreign = create(:food, :private_item, organization: other_organization)
      sign_in_coach(coach)

      expect do
        post base, params: { recipe: attributes.merge(foods: [ "", { food_id: foreign.id, quantity_g: "10" } ]) }
      end.not_to change(Recipe, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#recipe-foods-error")).to be_present
      expect(ingredient_ids).to be_empty
    end

    it "is 422 with an ingredients error for a quantity that isn't positive, and saves nothing" do
      sign_in_coach(coach)

      expect do
        post base, params: { recipe: attributes.merge(foods: [ "", { food_id: oats.id, quantity_g: "-5" } ]) }
      end.not_to change(Recipe, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#recipe-foods-error").text).to include(t("recipes.form.ingredients.invalid_quantity"))
      expect(page.at_css("form[action='#{base}']")).to be_present
      expect(ingredient_ids).to eq([ oats.id ])
    end
  end

  describe "GET /admin/panel/library/recipes/:id/edit" do
    it "renders the form of an own recipe with its ingredients in order and the computed macros" do
      oats = create(:food, name: "Copos de avena")
      milk = create(:food, name: "Leche")
      recipe = own_recipe(name: "Porridge", status: "draft", tags: %w[vegan custom_tag], kcal: 202, protein: 8.6,
                          carbs: 28.8, fat: 4.6, fiber_g: 4)
      create(:recipe_food, recipe: recipe, food: milk, quantity_g: 200, note: "fría")
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 80)
      sign_in_coach(coach)
      get "#{base}/#{recipe.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq("Porridge")
      expect(ingredient_ids).to eq([ milk.id, oats.id ])
      expect(page.css("li[data-row] input[name='recipe[foods][][quantity_g]']").pluck("value")).to eq(%w[200 80])
      expect(page.at_css("li[data-row] input[name='recipe[foods][][note]']")["value"]).to eq("fría")
      expect(page.at_css("[data-macro=kcal]").text.squish).to eq("202 kcal")
      expect(page.at_css("[data-macro=protein]").text.squish).to eq("8,6 g")
      expect(page.at_css("[data-macro=fiber]").text.squish).to eq("4 g")
      expect(response.body).to include(t("recipes.form.macros.hint_saved"))
      # A free-text tag outside the vocabulary stays (as a checked chip).
      expect(page.css("input[name='recipe[tags][]'][checked]").pluck("value")).to contain_exactly("vegan", "custom_tag")
      expect(page.at_css("select[name='recipe[status]']")).to be_present
      expect(page.at_css("form[action='#{base}/#{recipe.id}'] input[name=_method][value=delete]")).to be_present
    end

    it "lets a coach edit another coach's recipe but not change its status or delete it" do
      recipe = own_recipe(creator: other_coach, name: "Gazpacho")
      sign_in_coach(coach)
      get "#{base}/#{recipe.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='recipe[status]']")).to be_nil
      expect(page.at_css("form[action='#{base}/#{recipe.id}'] input[name=_method][value=delete]")).to be_nil
    end

    it "gives the owner the status and delete controls on another coach's recipe" do
      recipe = own_recipe(creator: coach, name: "Gazpacho")
      sign_in_coach(owner)
      get "#{base}/#{recipe.id}/edit"

      expect(page.at_css("select[name='recipe[status]']")).to be_present
      expect(page.at_css("form[action='#{base}/#{recipe.id}'] input[name=_method][value=delete]")).to be_present
    end

    it "gives the assistant a draft without status or delete controls, and 403 on a published one" do
      draft = own_recipe(name: "Hummus", status: "draft")
      published = own_recipe(name: "Lentejas")
      sign_in_coach(assistant)

      get "#{base}/#{draft.id}/edit"
      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='recipe[status]']")).to be_nil
      expect(page.at_css("form[action='#{base}/#{draft.id}'] input[name=_method][value=delete]")).to be_nil

      get "#{base}/#{published.id}/edit"
      expect(response).to have_http_status(:forbidden)
    end

    it "is 403 for a global recipe, with the read-only page showing it and offering a copy" do
      global = create(:recipe, name: "Paella", instructions: "Sofreír y cocer.")
      create(:recipe_food, recipe: global, food: create(:food, name: "Arroz bomba"), quantity_g: 90)
      sign_in_coach(coach)
      get "#{base}/#{global.id}/edit"

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Paella", t("recipes.read_only.title"), "Arroz bomba", "90 g", "Sofreír y cocer.")
      expect(page.at_css("form[action='#{base}/#{global.id}/duplicate']")).to be_present
    end

    it "is 404 for another organization's recipe and for a global draft, leaking nothing" do
      foreign = create(:recipe, :private_item, organization: other_organization, name: "Secreto ajeno")
      global_draft = create(:recipe, :draft, name: "Borrador interno")
      sign_in_coach(owner)

      [ foreign, global_draft ].each do |recipe|
        get "#{base}/#{recipe.id}/edit"
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(recipe.name)
      end
    end
  end

  describe "PATCH /admin/panel/library/recipes/:id" do
    let(:oats) { create(:food, kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7, fiber_100g: 10) }
    let(:milk) { create(:food, kcal_100g: 50, protein_100g: 3.4, carbs_100g: 4.8, fat_100g: 1.8, fiber_100g: 0) }

    it "replaces the ingredients (order included) and recomputes the macros" do
      recipe = own_recipe(name: "Porridge", base_servings: 1, status: "draft")
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 100)
      sign_in_coach(coach)

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Porridge", base_servings: "2", status: "published",
                                                        tags: [ "" ],
                                                        foods: [ "", { food_id: milk.id, quantity_g: "200", note: "" },
                                                                 { food_id: oats.id, quantity_g: "80", note: "" } ] } }

      expect(response).to redirect_to(base)
      recipe.reload
      expect(recipe.recipe_foods.order(:created_at, :id).map(&:food_id)).to eq([ milk.id, oats.id ])
      expect(recipe).to have_attributes(status: "published", tags: [], kcal: 202, protein: 8.6)
    end

    it "is 422 with an ingredients error for a quantity that isn't positive, and keeps the stored ingredients" do
      recipe = own_recipe(name: "Porridge")
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 100)
      sign_in_coach(coach)

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Porridge",
                                                        foods: [ "", { food_id: milk.id, quantity_g: "-5" } ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#recipe-foods-error").text).to include(t("recipes.form.ingredients.invalid_quantity"))
      expect(ingredient_ids).to eq([ milk.id ])
      expect(recipe.reload.recipe_foods.map(&:food_id)).to eq([ oats.id ])
    end

    it "clears the ingredients when the list comes empty" do
      recipe = own_recipe(name: "Porridge")
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 100)
      sign_in_coach(coach)

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Porridge", foods: [ "" ] } }

      expect(response).to redirect_to(base)
      expect(recipe.reload.recipe_foods).to be_empty
      expect(recipe.kcal).to eq(0)
    end

    it "keeps the ingredients when no list is sent at all" do
      recipe = own_recipe(name: "Porridge")
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 100)
      sign_in_coach(coach)

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Porridge de avena" } }

      expect(recipe.reload.name).to eq("Porridge de avena")
      expect(recipe.recipe_foods.map(&:food_id)).to eq([ oats.id ])
    end

    it "re-renders the form (422) with the stored name and the submitted rows, saving nothing" do
      recipe = own_recipe(name: "Porridge")
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 100)
      sign_in_coach(coach)

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "", base_servings: "0",
                                                        foods: [ "", { food_id: milk.id, quantity_g: "250", note: "" } ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("h1").text).to eq("Porridge")
      expect(page.at_css("#recipe-base_servings-error")).to be_present
      expect(ingredient_ids).to eq([ milk.id ])
      expect(recipe.reload.recipe_foods.map(&:food_id)).to eq([ oats.id ])
    end

    it "is 403 for an assistant publishing a draft, and changes nothing" do
      recipe = own_recipe(name: "Hummus", status: "draft")
      sign_in_coach(assistant)
      patch "#{base}/#{recipe.id}", params: { recipe: { status: "published" } }

      expect(response).to have_http_status(:forbidden)
      expect(recipe.reload.status).to eq("draft")
    end

    it "is 403 for a coach forcing the status of another coach's recipe, but lets them edit its content" do
      recipe = own_recipe(creator: other_coach, name: "Gazpacho", status: "draft")
      sign_in_coach(coach)

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Gazpacho andaluz", status: "published" } }
      expect(response).to have_http_status(:forbidden)
      expect(recipe.reload).to have_attributes(name: "Gazpacho", status: "draft")

      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Gazpacho andaluz" } }
      expect(response).to redirect_to(base)
      expect(recipe.reload).to have_attributes(name: "Gazpacho andaluz", status: "draft")
    end

    it "lets an assistant edit a draft's content and ingredients" do
      recipe = own_recipe(name: "Hummus", status: "draft")
      sign_in_coach(assistant)
      patch "#{base}/#{recipe.id}", params: { recipe: { name: "Hummus de garbanzo",
                                                        foods: [ "", { food_id: oats.id, quantity_g: "50" } ] } }

      expect(response).to redirect_to(base)
      expect(recipe.reload.name).to eq("Hummus de garbanzo")
      expect(recipe.recipe_foods.map(&:food_id)).to eq([ oats.id ])
    end

    it "is 403 for a global recipe and 404 for another organization's" do
      global = create(:recipe, name: "Paella")
      foreign = create(:recipe, :private_item, organization: other_organization, name: "Ajena")
      sign_in_coach(owner)

      patch "#{base}/#{global.id}", params: { recipe: { name: "Mía" } }
      expect(response).to have_http_status(:forbidden)
      patch "#{base}/#{foreign.id}", params: { recipe: { name: "Mía" } }
      expect(response).to have_http_status(:not_found)
      expect([ global.reload.name, foreign.reload.name ]).to eq([ "Paella", "Ajena" ])
    end
  end

  describe "DELETE /admin/panel/library/recipes/:id" do
    it "deletes an own recipe (coach, creator) with its ingredients" do
      recipe = with_food(own_recipe(name: "Porridge"))
      sign_in_coach(coach)

      expect { delete "#{base}/#{recipe.id}" }.to change(Recipe, :count).by(-1).and change(RecipeFood, :count).by(-1)
      expect(response).to redirect_to(base)
      follow_redirect!
      expect(response.body).to include(t("flash.destroyed", name: "Porridge"))
    end

    it "keeps a recipe in use in a plan or a block and explains why" do
      in_plan = own_recipe(name: "Lentejas")
      create(:meal, recipe: in_plan)
      in_block = own_recipe(name: "Garbanzos")
      create(:block_recipe, block: create(:block, :meal, organization: organization), recipe: in_block, meal_type: nil)
      sign_in_coach(owner)

      [ in_plan, in_block ].each do |recipe|
        expect { delete "#{base}/#{recipe.id}" }.not_to change(Recipe, :count)
        expect(response).to redirect_to("#{base}/#{recipe.id}/edit")
        follow_redirect!
        expect(response.body).to include(t("recipes.flash.in_use"))
      end
    end

    it "is 403 for a global recipe, an assistant's own draft, and a coach on another coach's recipe" do
      global = create(:recipe)
      draft = own_recipe(creator: assistant, status: "draft")
      others = own_recipe(creator: other_coach)

      [ [ coach, global ], [ assistant, draft ], [ coach, others ] ].each do |user, recipe|
        sign_in_coach(user)
        expect { delete "#{base}/#{recipe.id}" }.not_to change(Recipe, :count)
        expect(response).to have_http_status(:forbidden)
      end
    end

    it "lets the owner delete another coach's recipe" do
      recipe = own_recipe(creator: coach, name: "Gazpacho")
      sign_in_coach(owner)

      expect { delete "#{base}/#{recipe.id}" }.to change(Recipe, :count).by(-1)
      expect(response).to redirect_to(base)
    end

    it "is 404 for another organization's recipe" do
      foreign = create(:recipe, :private_item, organization: other_organization)
      sign_in_coach(owner)

      expect { delete "#{base}/#{foreign.id}" }.not_to change(Recipe, :count)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /admin/panel/library/recipes/:id/duplicate" do
    it "copies a global recipe with its ingredients as an own draft and opens its form" do
      global = create(:recipe, name: "Paella")
      rice = create(:food, name: "Arroz bomba")
      create(:recipe_food, recipe: global, food: rice, quantity_g: 90)
      sign_in_coach(assistant)

      expect { post "#{base}/#{global.id}/duplicate" }.to change(Recipe, :count).by(1)

      copy = Recipe.order(:created_at).last
      expect(copy).to have_attributes(name: "Paella", organization: organization, created_by: assistant,
                                      status: "draft", copied_from_id: global.id)
      expect(response).to redirect_to("#{base}/#{copy.id}/edit")
      follow_redirect!
      expect(response.body).to include(t("flash.duplicated"))
      expect(ingredient_ids).to eq([ rice.id ])
    end

    it "is 404 for another organization's recipe and a global draft" do
      foreign = create(:recipe, :private_item, organization: other_organization)
      draft = create(:recipe, :draft)
      sign_in_coach(coach)

      [ foreign, draft ].each do |recipe|
        expect { post "#{base}/#{recipe.id}/duplicate" }.not_to change(Recipe, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "PUT/DELETE /admin/panel/library/recipes/:id/favorite" do
    let(:global) { create(:recipe, name: "Paella") }
    let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html" } }

    it "marks and unmarks a favourite with a Turbo Stream that morphs the toggle" do
      sign_in_coach(assistant)

      put "#{base}/#{global.id}/favorite", headers: turbo_stream
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include("favorite_recipe_#{global.id}", 'method="morph"', 'aria-pressed="true"')
      expect(LibraryFavorite.exists?(user: assistant, item: global)).to be(true)

      delete "#{base}/#{global.id}/favorite", headers: turbo_stream
      expect(response.body).to include('aria-pressed="false"')
      expect(LibraryFavorite.exists?(user: assistant, item: global)).to be(false)
    end

    it "redirects back to the list with its filters without Turbo" do
      sign_in_coach(coach)
      put "#{base}/#{global.id}/favorite", params: { q: "pae", tags: %w[vegan], meal_type: "lunch" }

      expect(response).to redirect_to("#{base}?#{{ meal_type: 'lunch', q: 'pae', tags: %w[vegan] }.to_query}")
      expect(LibraryFavorite.exists?(user: coach, item: global)).to be(true)
    end

    it "is 404 for a global draft and another organization's recipe" do
      sign_in_coach(coach)

      [ create(:recipe, :draft), create(:recipe, :private_item, organization: other_organization) ].each do |recipe|
        put "#{base}/#{recipe.id}/favorite"
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "without a coach session" do
    it "redirects to the sign-in page" do
      get base

      expect(response).to redirect_to("/admin/sign_in")
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

# Coach panel exercise library (NUTRI-051): list with search and filters,
# create/edit own exercises, duplicate, delete and favourites, over the
# API's domain code (Library::*, LibraryItemPolicy). Scope first (another
# organization's item or a global draft → 404), then authorize (→ 403).
RSpec.describe "Coach panel exercise library", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_organization) { create(:organization) }

  let(:base) { "/admin/panel/library/exercises" }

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

  def own_exercise(creator: coach, **attributes)
    create(:exercise, :private_item, organization: organization, created_by: creator, **attributes)
  end

  def t(key, **options)
    I18n.t("backoffice.panel.library.#{key}", **options)
  end

  describe "GET /admin/panel/library/exercises" do
    let!(:squat) { create(:exercise, name: "Sentadilla", sport: "strength", muscle_group: "legs", level: "beginner") }
    let!(:run) do
      create(:exercise, name: "Rodaje suave", sport: "road", type: "cardio", muscle_group: "full_body",
                        level: "intermediate", metrics: %w[duration_minutes])
    end
    let!(:own_press) { own_exercise(name: "Press militar", muscle_group: "shoulders", level: "advanced") }
    let!(:own_draft) { own_exercise(name: "Zancada búlgara", status: "draft") }

    before do
      create(:exercise, :draft, name: "Borrador global")
      create(:exercise, :private_item, organization: other_organization, name: "Ajeno del otro club")
    end

    it "lists the published global catalog plus the organization's own items, by name" do
      sign_in_coach(coach)
      get base

      expect(response).to have_http_status(:ok)
      expect(list_names).to eq([ "Press militar", "Rodaje suave", "Sentadilla", "Zancada búlgara" ])
      expect(response.body).not_to include("Borrador global", "Ajeno del otro club")
      expect(page.at_css("h1").text).to eq(t("title"))
      expect(response.body).to include(t("list.count", count: 4))
    end

    it "marks own and global items, drafts, and links only own items to their form" do
      sign_in_coach(coach)
      get base

      own_row = page.at_css("li#exercise_#{own_draft.id}")
      expect(own_row.text).to include(t("list.own"), I18n.t("backoffice.shared.status.draft"))
      expect(own_row.at_css("a[href='#{base}/#{own_draft.id}/edit']")).to be_present

      global_row = page.at_css("li#exercise_#{squat.id}")
      expect(global_row.text).to include(t("list.global"), "Fuerza", "Pierna", "Principiante")
      expect(global_row.text).not_to include(I18n.t("backoffice.shared.status.draft"))
      expect(global_row.at_css("a[href$='/edit']")).to be_nil
      expect(global_row.at_css("form[action='#{base}/#{squat.id}/duplicate']")).to be_present
    end

    it "renders the search box with the / shortcut and the filter selects" do
      sign_in_coach(coach)
      get base

      search = page.at_css("input#library-search")
      expect(search["data-controller"]).to eq("hotkey")
      expect(search["data-action"]).to include("keydown@window->hotkey#focus")
      expect(page.at_css("form[role=search]")["data-turbo-frame"]).to eq("library_list")
      %w[sport type muscle_group level origin status].each do |key|
        expect(page.at_css("select[name='#{key}']")).to be_present, key
      end
      expect(page.at_css("input[type=checkbox][name=favorites]")).to be_present
    end

    it "searches by name, accent-insensitively" do
      sign_in_coach(coach)
      get base, params: { q: "zancada bulgara" }

      expect(list_names).to eq([ "Zancada búlgara" ])
      expect(page.at_css("input#library-search")["value"]).to eq("zancada bulgara")
    end

    it "filters by sport, type, muscle group, level, origin and status" do
      sign_in_coach(coach)

      {
        { sport: "road" } => [ "Rodaje suave" ],
        { type: "cardio" } => [ "Rodaje suave" ],
        { muscle_group: "shoulders" } => [ "Press militar" ],
        { level: "beginner" } => [ "Sentadilla" ],
        { origin: "organization" } => [ "Press militar", "Zancada búlgara" ],
        { origin: "global" } => [ "Rodaje suave", "Sentadilla" ],
        { status: "draft" } => [ "Zancada búlgara" ],
        { origin: "organization", status: "published" } => [ "Press militar" ]
      }.each do |params, names|
        get base, params: params
        expect(list_names).to eq(names), "filters #{params.inspect}"
      end
      expect(page.at_css("select[name=status] option[selected]")["value"]).to eq("published")
    end

    it "filters by the user's favourites" do
      Library::Favorites.add(coach, run)
      Library::Favorites.add(other_coach, squat)
      sign_in_coach(coach)
      get base, params: { favorites: "true" }

      expect(list_names).to eq([ "Rodaje suave" ])
      expect(page.at_css("input[name=favorites][checked]")).to be_present
    end

    it "answers a Turbo Frame request with only the list" do
      sign_in_coach(coach)
      get base, params: { q: "press" }, headers: { "Turbo-Frame" => "library_list" }

      expect(response).to have_http_status(:ok)
      expect(page.css("turbo-frame#library_list")).to be_present
      expect(list_names).to eq([ "Press militar" ])
      # The frame layout: no app shell (sidebar) around it; only the
      # page's own library tabs.
      expect(page.css("a[href='/admin/panel/clients']")).to be_empty
    end

    it "shows a no-results message with the query and a way to clear the filters" do
      sign_in_coach(coach)
      get base, params: { q: "inexistente" }

      expect(list_names).to be_empty
      expect(response.body).to include(t("list.no_results_query", query: "inexistente"), t("filters.clear"))
    end

    it "shows the favourite state of each row as a pressed toggle" do
      Library::Favorites.add(coach, squat)
      sign_in_coach(coach)
      get base

      starred = page.at_css("#favorite_exercise_#{squat.id} button")
      expect(starred["aria-pressed"]).to eq("true")
      expect(page.at_css("#favorite_exercise_#{squat.id} input[name=_method]")["value"]).to eq("delete")
      expect(page.at_css("#favorite_exercise_#{run.id} button")["aria-pressed"]).to eq("false")
      expect(page.at_css("#favorite_exercise_#{run.id} input[name=_method]")["value"]).to eq("put")
    end

    it "shows the «Nuevo ejercicio» button to every library editor, assistants included" do
      [ owner, coach, assistant ].each do |user|
        sign_in_coach(user)
        get base
        expect(page.css("a[href='#{base}/new']")).to be_present
      end
    end

    it "does not link the assistant to a published own item (only drafts are theirs to edit)" do
      sign_in_coach(assistant)
      get base

      expect(page.at_css("li#exercise_#{own_press.id} a[href$='/edit']")).to be_nil
      expect(page.at_css("li#exercise_#{own_press.id} form[action$='/duplicate']")).to be_present
      expect(page.at_css("li#exercise_#{own_draft.id} a[href$='/edit']")).to be_present
    end
  end

  describe "GET /admin/panel/library/exercises with an empty library" do
    it "shows the empty state with the call to action" do
      sign_in_coach(coach)
      get base

      expect(response.body).to include(t("empty.title"), t("empty.body"))
      expect(page.css("turbo-frame#library_list a[href='#{base}/new']")).to be_present
      expect(page.at_css("input#library-search")).to be_nil
    end
  end

  describe "GET /admin/panel/library/exercises/new" do
    it "renders the form with every metric chip and the status control for a coach" do
      sign_in_coach(coach)
      get "#{base}/new"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("input[name='exercise[name]']")).to be_present
      expect(page.css("input[name='exercise[metrics][]'][type=checkbox]").size).to eq(Sport::METRICS.size)
      expect(page.at_css("select[name='exercise[status]']")).to be_present
      map = JSON.parse(page.at_css("form[data-controller~='library-metrics']")["data-library-metrics-map-value"])
      expect(map["boxing"]).to eq(Sport.metrics_for("boxing"))
    end

    it "hides the status control from an assistant (their items stay drafts)" do
      sign_in_coach(assistant)
      get "#{base}/new"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='exercise[status]']")).to be_nil
      expect(response.body).to include(t("form.status_locked_draft"))
    end
  end

  describe "POST /admin/panel/library/exercises" do
    let(:attributes) do
      { name: "Remo con barra", type: "strength", sport: "strength", muscle_group: "back", equipment: "gym",
        level: "intermediate", metrics: [ "", "sets", "reps" ], image_url: "https://img.test/remo.jpg",
        video_url: "https://video.test/remo", status: "published" }
    end

    it "creates an own exercise (coach, published) and goes back to the list" do
      sign_in_coach(coach)

      expect { post base, params: { exercise: attributes } }.to change(Exercise, :count).by(1)

      exercise = Exercise.find_by!(name: "Remo con barra")
      expect(exercise).to have_attributes(organization: organization, created_by: coach, status: "published",
                                          metrics: %w[sets reps], image_origin: "own", muscle_group: "back")
      expect(response).to redirect_to(base)
      follow_redirect!
      expect(response.body).to include(t("flash.created", name: "Remo con barra"))
    end

    it "saves the instructions" do
      sign_in_coach(coach)
      post base, params: { exercise: attributes.merge(instructions: "Pull\nRelease") }

      expect(Exercise.find_by!(name: "Remo con barra").instructions).to eq("Pull\nRelease")
    end

    it "creates a draft for an assistant that sends no status" do
      sign_in_coach(assistant)
      post base, params: { exercise: attributes.except(:status) }

      expect(Exercise.find_by!(name: "Remo con barra").status).to eq("draft")
    end

    it "is 403 for an assistant forcing a published status, and creates nothing" do
      sign_in_coach(assistant)

      expect { post base, params: { exercise: attributes } }.not_to change(Exercise, :count)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))
    end

    it "re-renders the form with inline errors (422) and keeps what was typed" do
      sign_in_coach(coach)
      post base, params: { exercise: attributes.merge(name: "", image_url: "http://inseguro.test/x.jpg",
                                                      sport: "boxing", metrics: %w[weight_kg]) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#exercise-errors")).to be_present
      expect(page.at_css("input[name='exercise[name]']")["aria-invalid"]).to eq("true")
      expect(page.at_css("#exercise-name-error")).to be_present
      expect(page.at_css("#exercise-image_url-error")).to be_present
      expect(page.at_css("#exercise-metrics-error")).to be_present
      expect(page.at_css("input[name='exercise[image_url]']")["value"]).to eq("http://inseguro.test/x.jpg")
      expect(page.at_css("select[name='exercise[sport]'] option[selected]")["value"]).to eq("boxing")
      # Chips the chosen sport does not allow start hidden.
      expect(page.at_css("label[data-metric=weight_kg]")["hidden"]).not_to be_nil
      expect(page.at_css("label[data-metric=rounds]")["hidden"]).to be_nil
    end
  end

  describe "GET /admin/panel/library/exercises/:id/edit" do
    it "renders the form of an own exercise with its values" do
      exercise = own_exercise(name: "Press banca", metrics: %w[sets reps], status: "draft")
      sign_in_coach(coach)
      get "#{base}/#{exercise.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq("Press banca")
      expect(page.css("input[name='exercise[metrics][]'][checked]").pluck("value")).to contain_exactly("sets", "reps")
      expect(page.at_css("select[name='exercise[status]']")).to be_present
      expect(page.at_css("form[action='#{base}/#{exercise.id}'] input[name=_method][value=delete]")).to be_present
    end

    it "lets a coach edit another coach's item but not change its status or delete it" do
      exercise = own_exercise(creator: other_coach, name: "Peso muerto")
      sign_in_coach(coach)
      get "#{base}/#{exercise.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='exercise[status]']")).to be_nil
      expect(page.at_css("form[action='#{base}/#{exercise.id}'] input[name=_method][value=delete]")).to be_nil
    end

    it "gives the assistant a draft without status or delete controls" do
      exercise = own_exercise(name: "Plancha", status: "draft")
      sign_in_coach(assistant)
      get "#{base}/#{exercise.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='exercise[status]']")).to be_nil
      expect(page.at_css("form[action='#{base}/#{exercise.id}'] input[name=_method][value=delete]")).to be_nil
    end

    it "is 403 for an assistant on a published own item" do
      exercise = own_exercise(name: "Dominadas")
      sign_in_coach(assistant)
      get "#{base}/#{exercise.id}/edit"

      expect(response).to have_http_status(:forbidden)
    end

    it "is 403 for a global exercise, with the read-only page offering a copy" do
      global = create(:exercise, name: "Burpee")
      sign_in_coach(coach)
      get "#{base}/#{global.id}/edit"

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Burpee", t("read_only.title"))
      expect(page.at_css("form[action='#{base}/#{global.id}/duplicate']")).to be_present
    end

    it "is 404 for another organization's item and for a global draft, leaking nothing" do
      foreign = create(:exercise, :private_item, organization: other_organization, name: "Secreto ajeno")
      global_draft = create(:exercise, :draft, name: "Borrador interno")
      sign_in_coach(owner)

      [ foreign, global_draft ].each do |exercise|
        get "#{base}/#{exercise.id}/edit"
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(exercise.name)
      end
    end
  end

  describe "PATCH /admin/panel/library/exercises/:id" do
    it "updates an own exercise and goes back to the list" do
      exercise = own_exercise(name: "Press banca", status: "draft", metrics: %w[sets])
      sign_in_coach(coach)
      patch "#{base}/#{exercise.id}", params: { exercise: { name: "Press banca inclinado", status: "published",
                                                            metrics: [ "" ] } }

      expect(response).to redirect_to(base)
      expect(exercise.reload).to have_attributes(name: "Press banca inclinado", status: "published", metrics: [])
    end

    it "re-renders the form (422) with the stored name in the header" do
      exercise = own_exercise(name: "Press banca")
      sign_in_coach(coach)
      patch "#{base}/#{exercise.id}", params: { exercise: { name: "", level: "legendario" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("h1").text).to eq("Press banca")
      expect(page.at_css("#exercise-level-error")).to be_present
      expect(exercise.reload.name).to eq("Press banca")
    end

    it "is 403 for an assistant publishing a draft, and changes nothing" do
      exercise = own_exercise(name: "Plancha", status: "draft")
      sign_in_coach(assistant)
      patch "#{base}/#{exercise.id}", params: { exercise: { status: "published" } }

      expect(response).to have_http_status(:forbidden)
      expect(exercise.reload.status).to eq("draft")
    end

    it "lets an assistant edit a draft's content" do
      exercise = own_exercise(name: "Plancha", status: "draft")
      sign_in_coach(assistant)
      patch "#{base}/#{exercise.id}", params: { exercise: { name: "Plancha lateral" } }

      expect(response).to redirect_to(base)
      expect(exercise.reload.name).to eq("Plancha lateral")
    end

    it "is 403 for a coach changing the status of another coach's item" do
      exercise = own_exercise(creator: other_coach, status: "draft")
      sign_in_coach(coach)
      patch "#{base}/#{exercise.id}", params: { exercise: { status: "published" } }

      expect(response).to have_http_status(:forbidden)
      expect(exercise.reload.status).to eq("draft")
    end

    it "is 404 for another organization's item" do
      foreign = create(:exercise, :private_item, organization: other_organization, name: "Ajeno")
      sign_in_coach(owner)
      patch "#{base}/#{foreign.id}", params: { exercise: { name: "Mío" } }

      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.name).to eq("Ajeno")
    end
  end

  describe "DELETE /admin/panel/library/exercises/:id" do
    it "deletes an own exercise (coach, creator)" do
      exercise = own_exercise(name: "Press banca")
      sign_in_coach(coach)

      expect { delete "#{base}/#{exercise.id}" }.to change(Exercise, :count).by(-1)
      expect(response).to redirect_to(base)
      follow_redirect!
      expect(response.body).to include(t("flash.destroyed", name: "Press banca"))
    end

    it "lets the owner delete any own item" do
      exercise = own_exercise(creator: other_coach)
      sign_in_coach(owner)

      expect { delete "#{base}/#{exercise.id}" }.to change(Exercise, :count).by(-1)
    end

    it "keeps an item in use and explains why" do
      exercise = own_exercise(name: "Sentadilla frontal")
      create(:session_exercise, exercise: exercise)
      sign_in_coach(coach)

      expect { delete "#{base}/#{exercise.id}" }.not_to change(Exercise, :count)
      expect(response).to redirect_to("#{base}/#{exercise.id}/edit")
      follow_redirect!
      expect(response.body).to include(t("flash.in_use"))
    end

    it "is 403 for a global item, an assistant, and a coach on another coach's item" do
      global = create(:exercise)
      draft = own_exercise(status: "draft")
      others = own_exercise(creator: other_coach)

      [ [ coach, global ], [ assistant, draft ], [ coach, others ] ].each do |user, exercise|
        sign_in_coach(user)
        expect { delete "#{base}/#{exercise.id}" }.not_to change(Exercise, :count)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "POST /admin/panel/library/exercises/:id/duplicate" do
    it "copies a global exercise as an own draft and opens its form" do
      global = create(:exercise, name: "Burpee", metrics: %w[reps])
      sign_in_coach(assistant)

      expect { post "#{base}/#{global.id}/duplicate" }.to change(Exercise, :count).by(1)

      copy = Exercise.order(:created_at).last
      expect(copy).to have_attributes(name: "Burpee", organization: organization, created_by: assistant,
                                      status: "draft", copied_from_id: global.id)
      expect(response).to redirect_to("#{base}/#{copy.id}/edit")
      follow_redirect!
      expect(response.body).to include(t("flash.duplicated"))
    end

    it "is 404 for another organization's item" do
      foreign = create(:exercise, :private_item, organization: other_organization)
      sign_in_coach(coach)

      expect { post "#{base}/#{foreign.id}/duplicate" }.not_to change(Exercise, :count)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PUT/DELETE /admin/panel/library/exercises/:id/favorite" do
    let(:global) { create(:exercise, name: "Burpee") }
    let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html" } }

    it "marks and unmarks a favourite with a Turbo Stream that morphs the toggle" do
      sign_in_coach(assistant)

      put "#{base}/#{global.id}/favorite", headers: turbo_stream
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include("favorite_exercise_#{global.id}", 'method="morph"', 'aria-pressed="true"')
      expect(LibraryFavorite.exists?(user: assistant, item: global)).to be(true)

      delete "#{base}/#{global.id}/favorite", headers: turbo_stream
      expect(response.body).to include('aria-pressed="false"')
      expect(LibraryFavorite.exists?(user: assistant, item: global)).to be(false)
    end

    it "redirects back to the list with its filters without Turbo" do
      sign_in_coach(coach)
      put "#{base}/#{global.id}/favorite", params: { q: "bur", sport: "strength" }

      expect(response).to redirect_to("#{base}?q=bur&sport=strength")
      expect(LibraryFavorite.exists?(user: coach, item: global)).to be(true)
    end

    it "is 404 for a global draft" do
      draft = create(:exercise, :draft)
      sign_in_coach(coach)
      put "#{base}/#{draft.id}/favorite"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "without a coach session" do
    it "redirects to the sign-in page" do
      get base

      expect(response).to redirect_to("/admin/sign_in")
    end
  end
end

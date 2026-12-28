# frozen_string_literal: true

require "rails_helper"

# Coach panel training blocks (NUTRI-051): list per kind, the session /
# week / program editors (one form → Blocks::SaveBlock), 409 on a stale
# version and 422 with the submitted rows kept, duplicate and delete. Scope
# first (another organization's block → 404), then LibraryItemPolicy (→ 403
# page). Nutrition kinds (NUTRI-052): nutrition_blocks_spec.rb.
RSpec.describe "Coach panel blocks", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { member(:owner) }
  let(:coach) { member(:coach) }
  let(:other_coach) { member(:coach) }
  let(:assistant) { member(:assistant) }
  let(:squat) { create(:exercise, name: "Sentadilla") }
  let(:lunge) { create(:exercise, name: "Zancada") }
  let(:easy_run) { create(:exercise, name: "Rodaje suave", type: "cardio", sport: "road") }

  def member(role)
    create(:membership, organization: organization, role: role.to_s).user
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def session_block(name, by: coach, sport: nil, status: "draft", exercises: [ squat ])
    block = create(:block, organization: organization, name: name, sport: sport, status: status, created_by: by)
    exercises.each_with_index { |exercise, index| create(:block_exercise, block: block, exercise: exercise, position: index) }
    block
  end

  def week_block(name, by: coach, sessions: {})
    week = create(:block, :week, organization: organization, name: name, created_by: by)
    sessions.each_with_index do |(session, day), index|
      create(:block_slot, parent_block: week, child_block: session, day_offset: day, position: index)
    end
    week
  end

  def submitted_values(name)
    page.css("form#block-editor input[name='#{name}']").pluck("value")
  end

  def list_names
    page.css("turbo-frame#blocks_list li[id^='block_']").map { |li| li.at_css("a, span.font-semibold").text.squish }
  end

  describe "GET /admin/panel/blocks" do
    let!(:strength) { session_block("Fuerza A", sport: "strength", exercises: [ squat, lunge ]) }
    let!(:published) { session_block("Movilidad", status: "published") }
    let!(:week) { week_block("Semana base", sessions: { strength => 0, published => 2 }) }
    let!(:program) do
      create(:block, :program, organization: organization, name: "Bloque 4 semanas", created_by: coach).tap do |block|
        [ 0, 7, 14, 21 ].each_with_index do |day, index|
          create(:block_slot, parent_block: block, child_block: week, day_offset: day, position: index)
        end
      end
    end

    before do
      create(:block, :meal, organization: organization, name: "Desayuno")
      create(:block, name: "Ajena")
    end

    it "lists the sessions by default with sport, exercises count, draft chip and actions" do
      sign_in_coach(coach)
      get "/admin/panel/blocks"

      expect(response).to have_http_status(:ok)
      expect(list_names).to eq([ "Fuerza A", "Movilidad" ])
      row = page.at_css("li#block_#{strength.id}")
      expect(row.text).to include("Fuerza", I18n.t("backoffice.panel.blocks.list.items.training_session", count: 2),
                                  I18n.t("backoffice.panel.blocks.list.draft"))
      expect(page.at_css("li#block_#{published.id}").text).not_to include(I18n.t("backoffice.panel.blocks.list.draft"))
      expect(row.at_css("a[href='/admin/panel/blocks/#{strength.id}/edit']")).to be_present
      expect(row.at_css("form[action='/admin/panel/blocks/#{strength.id}/duplicate']")).to be_present
      expect(row.at_css("form[action='/admin/panel/blocks/#{strength.id}'] input[name=_method][value=delete]")).to be_present
      expect(page.at_css("a[href='/admin/panel/blocks/new?kind=training_session']")).to be_present
      tabs = page.at_css("nav[aria-label='#{I18n.t('backoffice.panel.blocks.tabs_label')}']")
      expect(tabs.at_css("a[aria-current=page]").text).to eq(I18n.t("backoffice.panel.blocks.tabs.training_session"))
      expect(response.body).not_to include("Desayuno", "Ajena")
    end

    it "lists the weeks with their sessions count" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "training_week" }

      expect(list_names).to eq([ "Semana base" ])
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.list.items.training_week", count: 2))
      expect(page.at_css("a[href='/admin/panel/blocks/new?kind=training_week']")).to be_present
    end

    it "lists the programs with their weeks and length" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "training_program" }

      expect(list_names).to eq([ "Bloque 4 semanas" ])
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.list.items.training_program", count: 4),
                                       I18n.t("backoffice.panel.blocks.list.length_weeks", count: 4))
    end

    it "searches by name (accent-insensitive) and answers a Turbo Frame request with the list only" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { q: "movilidád" }, headers: { "Turbo-Frame" => "blocks_list" }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("turbo-frame#blocks_list")).to be_present
      expect(page.at_css("#backoffice-main")).to be_nil
      expect(list_names).to eq([ "Movilidad" ])
    end

    it "says when nothing matches the search" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { q: "zzz" }

      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.panel.blocks.list.no_results", query: "zzz")))
    end

    it "filters the training kinds by sport, together with the kind and the search (NUTRI-114)" do
      session_block("Rondas de saco", sport: "boxing")
      sign_in_coach(coach)

      get "/admin/panel/blocks", params: { kind: "training_session", sport: "strength", q: "" }
      expect(list_names).to eq([ "Fuerza A" ])
      form = page.at_css("form[role=search]")
      expect(form.at_css("input[name=kind]")["value"]).to eq("training_session")
      expect(form.at_css("select[name=sport] option[selected]")["value"]).to eq("strength")

      get "/admin/panel/blocks", params: { sport: "boxing", q: "fuerza" }
      expect(list_names).to be_empty
      expect(page.at_css("form[role=search] input[name=q]")["value"]).to eq("fuerza")
    end

    it "says when a sport alone has no blocks, with a way to clear it (NUTRI-114)" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "training_session", sport: "swimming" }

      expect(page.text).to include(I18n.t("backoffice.panel.blocks.list.no_results_filters"))
      expect(page.at_css("turbo-frame#blocks_list a[href='/admin/panel/blocks?kind=training_session']")).to be_present
    end

    it "ignores the sport in the nutrition kinds, which have none (NUTRI-114)" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "meal", sport: "boxing" }

      expect(list_names).to eq([ "Desayuno" ])
      expect(page.at_css("select[name=sport]")).to be_nil
    end

    it "links to the templates of the same kind and sport, inside the frame the filter swaps (NUTRI-114)" do
      sign_in_coach(coach)
      { { kind: "training_week" } => "kind=training_week", { kind: "training_session", sport: "padel" } => "kind=training_session&sport=padel",
        { kind: "meal" } => "kind=meal" }.each do |params, query|
        get "/admin/panel/blocks", params: params, headers: { "Turbo-Frame" => "blocks_list" }
        expect(page.at_css("a[href^='/admin/panel/library/templates']")["href"]).to eq("/admin/panel/library/templates?#{query}")
      end
    end

    it "shows the empty state with its call to action when the kind has no blocks" do
      Block.where(organization: organization, kind: "training_program").destroy_all
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "training_program" }

      expect(response.body).to include(I18n.t("backoffice.panel.blocks.empty.training_program.title"))
      expect(page.css("a[href='/admin/panel/blocks/new?kind=training_program']").size).to eq(2)
      expect(page.at_css("a[href='/admin/panel/library/templates?kind=training_program']").text.squish)
        .to eq(I18n.t("backoffice.panel.blocks.templates_link"))
    end

    it "shows an assistant the blocks without delete buttons" do
      sign_in_coach(assistant)
      get "/admin/panel/blocks"

      expect(list_names).to eq([ "Fuerza A", "Movilidad" ])
      expect(page.css("turbo-frame#blocks_list input[name=_method][value=delete]")).to be_empty
      # A published block is not editable by an assistant: no edit link.
      expect(page.at_css("li#block_#{published.id} a[href$='/edit']")).to be_nil
      expect(page.at_css("li#block_#{strength.id} a[href$='/edit']")).to be_present
    end
  end

  describe "GET /admin/panel/blocks/new" do
    it "renders the session editor with sport, session type, status and the library picker" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "training_session" }

      expect(response).to have_http_status(:ok)
      form = page.at_css("form#block-editor[action='/admin/panel/blocks'][data-block-editor-kind-value=training_session]")
      expect(form).to be_present
      expect(form.at_css("input[name='block[kind]'][value=training_session]")).to be_present
      expect(form.at_css("select[name='block[sport]']")).to be_present
      expect(form.at_css("select[name='block[session_type]']")).to be_present
      expect(form.at_css("select[name='block[status]']")).to be_present
      expect(page.at_css("turbo-frame#block_picker_results[src^='/admin/panel/blocks/picker/exercises']")).to be_present
    end

    it "renders the week editor with seven days and the saved sessions picker" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "training_week" }

      expect(page.css("ol[data-block-editor-target=day]").size).to eq(7)
      expect(page.css("input[data-block-editor-target=dayCheck]").size).to eq(7)
      expect(page.at_css("select[name='block[sport]']")).to be_nil
      expect(page.at_css("turbo-frame#block_picker_results")["src"]).to include("parent_kind=training_week")
    end

    it "renders the program editor with «Repetir ×N»" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "training_program" }

      expect(page.at_css("input[data-block-editor-target=repeat]")).to be_present
      expect(page.at_css("turbo-frame#block_picker_results")["src"]).to include("parent_kind=training_program")
    end

    it "falls back to a session for an unknown kind" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "bogus" }

      expect(page.at_css("form#block-editor")["data-block-editor-kind-value"]).to eq("training_session")
    end

    it "shows an assistant no status select" do
      sign_in_coach(assistant)
      get "/admin/panel/blocks/new", params: { kind: "training_session" }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='block[status]']")).to be_nil
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.editor.draft_only"))
    end
  end

  describe "POST /admin/panel/blocks" do
    it "creates a session with its exercise rows in order, the duration in minutes stored in seconds and the metrics" do
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_session", name: "Rodaje con fuerza", sport: "road", session_type: "run", tags: "base, rodaje ",
        description: "", status: "published",
        exercises: [
          { exercise_id: easy_run.id, duration_unit: "minutes", duration: "40", distance_m: "8000", sets: "",
            intensity: "Z2", metrics: { pace: "5:30/km", rpe: "6", heart_rate_zone: "" } },
          { exercise_id: squat.id, duration_unit: "minutes", duration: "1.5", sets: "3", reps: "8-10", notes: "Lento" }
        ]
      } }

      block = Block.find_by!(name: "Rodaje con fuerza")
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(block).to have_attributes(kind: "training_session", sport: "road", session_type: "run",
                                       tags: %w[base rodaje], status: "published", created_by: coach, description: nil)
      rows = block.block_exercises.to_a
      expect(rows.map(&:exercise)).to eq([ easy_run, squat ])
      expect(rows.first).to have_attributes(position: 0, duration_seconds: 2400, distance_m: 8000, sets: nil, intensity: "Z2",
                                            metrics: { "pace" => "5:30/km", "rpe" => 6 })
      expect(rows.second).to have_attributes(position: 1, duration_seconds: 90, sets: 3, reps: "8-10", notes: "Lento",
                                             metrics: {})

      follow_redirect!
      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.panel.blocks.flash.created", name: "Rodaje con fuerza")))
      expect(page.css("li[data-row] input[name='block[exercises][][exercise_id]']").pluck("value")).to eq([ easy_run.id, squat.id ])
      expect(page.css("input[name='block[exercises][][duration]']").pluck("value")).to eq(%w[40 1.5])
    end

    it "stores a duration edited in seconds when the sport times work in seconds" do
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_session", name: "Saco", sport: "boxing",
        exercises: [ { exercise_id: squat.id, duration_unit: "seconds", duration: "180", rounds: "6", rest_seconds: "60" } ]
      } }

      row = Block.find_by!(name: "Saco").block_exercises.first
      expect(row).to have_attributes(duration_seconds: 180, rounds: 6, rest_seconds: 60)
    end

    it "creates a 4-session week from 3 saved sessions in a single POST, without adding any exercise (acceptance criterion)" do
      strength = session_block("Fuerza A", exercises: [ squat, lunge ])
      easy = session_block("Carrera suave", sport: "road", exercises: [ easy_run ])
      mobility = session_block("Movilidad", exercises: [ lunge ])
      exercise_rows = BlockExercise.count

      # «Fuerza A» ticked on Monday and Friday, «Carrera suave» on Wednesday, «Movilidad» on
      # Thursday: the form posts the four slots column by column, in one request.
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_week", name: "Semana base",
        slots: [
          { child_block_id: strength.id, day_offset: "0" }, { child_block_id: easy.id, day_offset: "2" },
          { child_block_id: mobility.id, day_offset: "3" }, { child_block_id: strength.id, day_offset: "4" }
        ]
      } }

      week = Block.find_by!(name: "Semana base")
      expect(response).to redirect_to("/admin/panel/blocks/#{week.id}/edit")
      expect(week.slots.map { |slot| [ slot.child_block.name, slot.day_offset ] })
        .to eq([ [ "Fuerza A", 0 ], [ "Carrera suave", 2 ], [ "Movilidad", 3 ], [ "Fuerza A", 4 ] ])
      expect(BlockExercise.count).to eq(exercise_rows)

      follow_redirect!
      expect(page.css("ol[data-day='0'] li[data-row]").text).to include("Fuerza A")
      expect(page.css("ol[data-day='3'] li[data-row]").text).to include("Movilidad")
      expect(page.css("ol[data-day='1'] li[data-row]")).to be_empty
      expect(page.at_css("[data-block-editor-target=count]").text.squish)
        .to eq(I18n.t("backoffice.panel.blocks.editor.week.count", count: 4))
    end

    it "creates a program repeating a week ×4 at offsets 0/7/14/21" do
      week = week_block("Semana base", sessions: { session_block("Fuerza A") => 0 })

      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_program", name: "Bloque 4 semanas",
        slots: [ 0, 7, 14, 21 ].map { |day| { child_block_id: week.id, day_offset: day.to_s } }
      } }

      program = Block.find_by!(name: "Bloque 4 semanas")
      expect(program.slots.map { |slot| [ slot.child_block_id, slot.day_offset ] }).to eq([ 0, 7, 14, 21 ].map { |day| [ week.id, day ] })

      follow_redirect!
      expect(page.css("[data-week-label]").map { |label| label.text.squish })
        .to eq((1..4).map { |n| I18n.t("backoffice.panel.blocks.editor.program.week_label", number: n) })
    end

    it "re-renders the form with 422, the errors and the submitted rows when a metric doesn't fit the sport" do
      sign_in_coach(coach)
      expect {
        post "/admin/panel/blocks", params: { block: {
          kind: "training_session", name: "Fuerza B", sport: "strength",
          exercises: [ { exercise_id: lunge.id, sets: "4" },
                       { exercise_id: squat.id, sets: "3", metrics: { pace: "4:30/km" } } ]
        } }
      }.not_to change(Block, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors").text).to include("Sentadilla:", "pace")
      expect(submitted_values("block[name]")).to eq([ "Fuerza B" ])
      expect(submitted_values("block[exercises][][exercise_id]")).to eq([ lunge.id, squat.id ])
      expect(submitted_values("block[exercises][][metrics][pace]")).to include("4:30/km")
      expect(page.at_css("form#block-editor")["data-block-editor-dirty-value"]).to eq("true")
    end

    it "is a 422 for a week slot outside the week, keeping the slot on screen" do
      session = session_block("Fuerza A")
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_week", name: "Semana rota", slots: [ { child_block_id: session.id, day_offset: "9" } ]
      } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors").text)
        .to include(I18n.t("activerecord.errors.models.block_slot.attributes.day_offset.outside_week"))
      expect(page.css("ol[data-day='6'] li[data-row]").text).to include("Fuerza A")
      expect(Block.where(name: "Semana rota")).to be_empty
    end

    it "is a 422 for a child block of another organization, which is not shown" do
      foreign = create(:block, name: "Sesión ajena")
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_week", name: "Semana", slots: [ { child_block_id: foreign.id, day_offset: "0" } ]
      } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors")).to be_present
      expect(response.body).not_to include("Sesión ajena")
    end

    it "is a 422 for an exercise out of the organization's library, which is not shown" do
      foreign = create(:exercise, :private_item, name: "Ejercicio ajeno")
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: {
        kind: "training_session", name: "Sesión", exercises: [ { exercise_id: foreign.id, sets: "3" } ]
      } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors")).to be_present
      expect(response.body).not_to include("Ejercicio ajeno")
    end

    it "is a 422 without a name" do
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: { kind: "training_week", name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("form#block-editor")["data-block-editor-kind-value"]).to eq("training_week")
    end

    it "rejects an unknown kind" do
      sign_in_coach(coach)
      expect {
        post "/admin/panel/blocks", params: { block: { kind: "bogus", name: "Desayuno" } }
      }.not_to change(Block, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "lets an assistant create a draft" do
      sign_in_coach(assistant)
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Borrador",
                                                     exercises: [ { exercise_id: squat.id, sets: "3" } ] } }

      expect(Block.find_by!(name: "Borrador")).to have_attributes(status: "draft", created_by: assistant)
    end

    it "forbids an assistant to create a published block (403 page)" do
      sign_in_coach(assistant)
      expect {
        post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Publicado", status: "published" } }
      }.not_to change(Block, :count)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include(I18n.t("backoffice.panel.forbidden.title"))
    end
  end

  describe "GET /admin/panel/blocks/:id/edit" do
    it "renders the stored rows, the version and the delete/duplicate actions" do
      block = session_block("Fuerza A", sport: "strength", exercises: [ squat, lunge ])
      sign_in_coach(coach)
      get "/admin/panel/blocks/#{block.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("form#block-editor[action='/admin/panel/blocks/#{block.id}'] input[name=_method][value=patch]")).to be_present
      expect(submitted_values("block[version]")).to eq([ "1" ])
      expect(submitted_values("block[exercises][][exercise_id]")).to eq([ squat.id, lunge.id ])
      expect(page.at_css("input[name='block[kind]']")).to be_nil
      # strength has no duration nor distance: those fields start hidden.
      row = page.at_css("li[data-row]")
      expect(row.at_css("[data-field=sets]")["hidden"]).to be_nil
      expect(row.at_css("[data-field=duration]")).to have_attribute("hidden")
      expect(row.at_css("[data-field=weight_kg]")["hidden"]).to be_nil
      expect(page.at_css("form[action='/admin/panel/blocks/#{block.id}/duplicate']")).to be_present
      expect(page.at_css("form[action='/admin/panel/blocks/#{block.id}'] input[name=_method][value=delete]")).to be_present
    end

    it "renders a program's weeks with their labels" do
      week = week_block("Semana base")
      program = create(:block, :program, organization: organization, name: "Programa", created_by: coach)
      create(:block_slot, parent_block: program, child_block: week, day_offset: 0, position: 0)
      create(:block_slot, parent_block: program, child_block: week, day_offset: 7, position: 0)
      sign_in_coach(coach)
      get "/admin/panel/blocks/#{program.id}/edit"

      expect(submitted_values("block[slots][][day_offset]")).to eq(%w[0 7])
      expect(page.css("li[data-row]").pluck("data-length-days")).to eq(%w[7 7])
    end

    it "lets a coach edit another coach's draft but not change its status" do
      block = session_block("Ajena", by: other_coach)
      sign_in_coach(coach)
      get "/admin/panel/blocks/#{block.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='block[status]']")).to be_nil
      expect(page.at_css("form[action='/admin/panel/blocks/#{block.id}'] input[name=_method][value=delete]")).to be_nil
    end

    it "lets an assistant edit a draft without the status select" do
      block = session_block("Borrador")
      sign_in_coach(assistant)
      get "/admin/panel/blocks/#{block.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select[name='block[status]']")).to be_nil
    end

    it "forbids an assistant to edit a published block (403 page)" do
      block = session_block("Publicado", status: "published")
      sign_in_coach(assistant)
      get "/admin/panel/blocks/#{block.id}/edit"

      expect(response).to have_http_status(:forbidden)
    end

    it "is a 404 for a block of another organization" do
      sign_in_coach(owner)
      get "/admin/panel/blocks/#{create(:block, name: 'Ajena').id}/edit"
      expect(response).to have_http_status(:not_found)

      get "/admin/panel/blocks/#{create(:block, :meal, name: 'Ajena').id}/edit"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH /admin/panel/blocks/:id" do
    let(:block) { session_block("Fuerza A", sport: "strength", exercises: [ squat, lunge ]) }

    it "replaces the rows and bumps the version" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{block.id}", params: { block: {
        name: "Fuerza A2", version: "1", tags: "",
        exercises: [ { exercise_id: lunge.id, sets: "5", reps: "5", metrics: { rir: "2", weight_kg: "62,5" } } ]
      } }

      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(block.reload).to have_attributes(name: "Fuerza A2", version: 2, sport: "strength", tags: [])
      expect(block.block_exercises.map { |row| [ row.exercise, row.sets, row.metrics ] })
        .to eq([ [ lunge, 5, { "rir" => 2, "weight_kg" => 62.5 } ] ])
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.flash.updated"))
    end

    it "empties the session when the form has no rows" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Fuerza A", version: "1" } }

      expect(block.reload.block_exercises).to be_empty
    end

    it "is a 409 on a stale version, with the banner and the submitted draft kept" do
      block.update!(version: 3)
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{block.id}", params: { block: {
        name: "Mi versión", version: "2", exercises: [ { exercise_id: lunge.id, sets: "4" } ]
      } }

      expect(response).to have_http_status(:conflict)
      expect(page.at_css("#block-stale").text).to include(I18n.t("backoffice.panel.blocks.editor.stale.title"))
      expect(page.at_css("#block-stale a[href='/admin/panel/blocks/#{block.id}/edit']").text)
        .to eq(I18n.t("backoffice.panel.blocks.editor.stale.reload"))
      expect(submitted_values("block[name]")).to eq([ "Mi versión" ])
      expect(submitted_values("block[version]")).to eq([ "2" ])
      expect(submitted_values("block[exercises][][exercise_id]")).to eq([ lunge.id ])
      expect(submitted_values("block[exercises][][sets]")).to eq([ "4" ])
      expect(block.reload).to have_attributes(name: "Fuerza A", version: 3)
      expect(block.block_exercises.size).to eq(2)
    end

    it "is a 422 when a metric doesn't fit the sport, leaving the block untouched" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{block.id}", params: { block: {
        name: "Fuerza A", version: "1", exercises: [ { exercise_id: squat.id, metrics: { pace: "4:30/km" } } ]
      } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors").text).to include("Sentadilla")
      expect(submitted_values("block[exercises][][metrics][pace]")).to eq([ "4:30/km" ])
      expect(block.reload.block_exercises.size).to eq(2)
      expect(block.version).to eq(1)
    end

    it "is a 422 when the kind changes" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{block.id}", params: { block: { kind: "training_week", name: "Fuerza A", version: "1" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(block.reload.kind).to eq("training_session")
    end

    it "lets a coach publish their own block" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Fuerza A", status: "published", version: "1",
                                                                  exercises: [ { exercise_id: squat.id } ] } }

      expect(block.reload.status).to eq("published")
    end

    it "forbids an assistant to publish (403) and a coach to publish another coach's block (403)" do
      sign_in_coach(assistant)
      patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Fuerza A", status: "published", version: "1" } }
      expect(response).to have_http_status(:forbidden)

      others = session_block("Ajena", by: other_coach)
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{others.id}", params: { block: { name: "Ajena", status: "published", version: "1" } }
      expect(response).to have_http_status(:forbidden)
      expect(others.reload.status).to eq("draft")
    end

    it "is a 404 for a block of another organization" do
      foreign = create(:block, name: "Ajena")
      sign_in_coach(owner)
      patch "/admin/panel/blocks/#{foreign.id}", params: { block: { name: "Mía", version: "1" } }

      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.name).to eq("Ajena")
    end
  end

  describe "POST /admin/panel/blocks/:id/duplicate" do
    it "copies the block as a draft of the user and opens the copy's editor" do
      block = session_block("Fuerza A", status: "published", exercises: [ squat, lunge ])
      sign_in_coach(assistant)
      post "/admin/panel/blocks/#{block.id}/duplicate"

      copy = Block.where(copied_from_id: block.id).sole
      expect(response).to redirect_to("/admin/panel/blocks/#{copy.id}/edit")
      expect(copy).to have_attributes(name: "Fuerza A", status: "draft", created_by: assistant)
      expect(copy.block_exercises.map(&:exercise)).to eq([ squat, lunge ])
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.flash.duplicated"))
    end

    it "is a 404 for a block of another organization" do
      sign_in_coach(owner)
      post "/admin/panel/blocks/#{create(:block).id}/duplicate"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE /admin/panel/blocks/:id" do
    it "deletes the coach's own block" do
      block = session_block("Fuerza A")
      sign_in_coach(coach)
      delete "/admin/panel/blocks/#{block.id}"

      expect(response).to redirect_to("/admin/panel/blocks?kind=training_session")
      expect(Block.exists?(block.id)).to be(false)
      follow_redirect!
      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.panel.blocks.flash.destroyed", name: "Fuerza A")))
    end

    it "keeps a block used in a week and says why" do
      block = session_block("Fuerza A")
      week_block("Semana base", sessions: { block => 0 })
      sign_in_coach(owner)
      delete "/admin/panel/blocks/#{block.id}"

      expect(response).to redirect_to("/admin/panel/blocks?kind=training_session")
      expect(Block.exists?(block.id)).to be(true)
      follow_redirect!
      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.panel.blocks.flash.in_use", name: "Fuerza A")))
    end

    it "lets the owner delete any block" do
      block = session_block("Ajena", by: other_coach)
      sign_in_coach(owner)
      delete "/admin/panel/blocks/#{block.id}"

      expect(Block.exists?(block.id)).to be(false)
    end

    it "forbids an assistant and a coach on another coach's block (403)" do
      block = session_block("Ajena", by: other_coach)
      sign_in_coach(assistant)
      delete "/admin/panel/blocks/#{block.id}"
      expect(response).to have_http_status(:forbidden)

      sign_in_coach(coach)
      delete "/admin/panel/blocks/#{block.id}"
      expect(response).to have_http_status(:forbidden)
      expect(Block.exists?(block.id)).to be(true)
    end

    it "is a 404 for a block of another organization" do
      foreign = create(:block)
      sign_in_coach(owner)
      delete "/admin/panel/blocks/#{foreign.id}"

      expect(response).to have_http_status(:not_found)
      expect(Block.exists?(foreign.id)).to be(true)
    end
  end

  it "sends a visitor who isn't signed in to the sign-in page" do
    get "/admin/panel/blocks"

    expect(response).to redirect_to("/admin/sign_in")
  end
end

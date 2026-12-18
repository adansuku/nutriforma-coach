# frozen_string_literal: true

require "rails_helper"

# AI images of the organization's recipes and exercises in the coach panel
# (NUTRI-058): the «Imagen con IA» panel on the edit screens, the batch action
# of the library lists and the «Borradores de imagen» screen, over
# Images::StartItem / StartBatch / Approve / Discard (the fake provider, never
# a real API). Scope first (another organization's item or draft → 404), then
# LibraryItemPolicy and the services' Images::Access (→ 403 page).
RSpec.describe "Coach panel item images", type: :request do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_organization) { create(:organization) }
  let(:base) { "/admin/panel/library" }

  let!(:recipe_style) { create(:image_style, :active, organization: organization) }
  let!(:exercise_style) { create(:image_style, :active, :exercise, organization: organization) }
  let!(:exercise) { create(:exercise, :private_item, organization: organization, created_by: coach, name: "Sentadilla copa") }
  let!(:recipe) { create(:recipe, :private_item, organization: organization, created_by: coach, name: "Bowl de quinoa") }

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

  def t(key, **options)
    I18n.t("backoffice.item_images.#{key}", **options)
  end

  def draft_for(item, **attributes)
    create(:image_generation, :pending_draft, image_style: item.is_a?(Recipe) ? recipe_style : exercise_style,
                                              sample: item, organization: item.organization, **attributes)
  end

  def frame_for(generation)
    page.at_css("turbo-frame##{ActionView::RecordIdentifier.dom_id(generation)}")
  end

  describe "the «Imagen con IA» panel on the edit screen" do
    it "shows the owner the style, the cost, the budget, the current image and the form, for exercises and recipes" do
      sign_in_coach(owner)

      [ [ exercise, "#{base}/exercises/#{exercise.id}/edit", exercise_style ],
        [ recipe, "#{base}/recipes/#{recipe.id}/edit", recipe_style ] ].each do |item, path, style|
        get path
        expect(response).to have_http_status(:ok)
        panel = page.at_css("section#item-image-panel")
        expect(panel.at_css("h2").text).to eq(t("panel.title"))
        expect(panel.at_css("[data-item-image-style]").text).to eq(style.name)
        expect(panel.at_css("[data-item-image-budget]").text.squish).to include("5")
        expect(panel.at_css("[data-item-image-current]").text).to include(t("panel.no_image"))
        form = panel.at_css("form#item-image-form")
        expect(form["action"]).to eq("#{base}/#{item.class.name.downcase.pluralize}/#{item.id}/images")
        expect(form.at_css("input[name='image[note]'][maxlength='200']")).to be_present
        expect(form.at_css("button[type=submit]").text.squish).to eq(t("panel.submit"))
        expect(panel.at_css("#item-images-empty")).to be_present
      end
    end

    it "shows the current image and its credit" do
      exercise.update!(image_url: "https://example.com/squat.jpg", image_origin: "stock", image_credit: "Unsplash · Ana")
      sign_in_coach(owner)

      get "#{base}/exercises/#{exercise.id}/edit"

      current = page.at_css("[data-item-image-current]")
      expect(current.at_css("img")["src"]).to eq("https://example.com/squat.jpg")
      expect(current.text).to include("Unsplash · Ana")
    end

    it "explains there is no style instead of offering the form" do
      recipe_style.update!(active: false)
      sign_in_coach(owner)

      get "#{base}/recipes/#{recipe.id}/edit"

      panel = page.at_css("section#item-image-panel")
      expect(panel.at_css("[data-item-image-no-style]").text).to include(I18n.t("images.item_kinds.recipe"))
      expect(panel.at_css("form#item-image-form")).to be_nil
    end

    it "shows a coach the form and an assistant the form on a draft item" do
      draft = create(:exercise, :private_item, :draft, organization: organization, name: "En borrador")
      sign_in_coach(coach)
      get "#{base}/exercises/#{exercise.id}/edit"
      expect(page.at_css("form#item-image-form")).to be_present

      reset!
      sign_in_coach(assistant)
      get "#{base}/exercises/#{draft.id}/edit"
      expect(page.at_css("form#item-image-form")).to be_present
      expect(page.at_css("[data-item-image-no-access]")).to be_nil
    end

    it "shows polling cards for running generations and approve/discard for pending drafts" do
      running = create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: organization,
                                                 status: "running")
      sign_in_coach(owner)
      get "#{base}/recipes/#{recipe.id}/edit"

      card = frame_for(running)
      expect(card["data-controller"]).to eq("ai-generation-poll")
      expect(card["data-ai-generation-poll-url-value"]).to eq("#{base}/images/#{running.id}")
      expect(page.at_css("[data-item-image-busy]")).to be_present
      expect(page.at_css("form#item-image-form button[type=submit]")["disabled"]).to be_present

      running.destroy!
      draft = draft_for(recipe)
      get "#{base}/recipes/#{recipe.id}/edit"
      card = frame_for(draft)
      expect(card["data-controller"]).to be_nil
      expect(card.at_css("img[data-item-image-draft]")).to be_present
      expect(card.at_css("form[action='#{base}/images/#{draft.id}/approve']")).to be_present
      expect(card.at_css("form[action='#{base}/images/#{draft.id}/discard']")).to be_present
      expect(card.at_css("details summary").text).to eq(t("card.regenerate"))
    end
  end

  it "leaves the drafts of a deleted item out of the drafts screen and its badge" do
    gone = draft_for(recipe)
    kept = draft_for(exercise)
    recipe.destroy!
    sign_in_coach(owner)

    get "#{base}/images"

    expect(frame_for(gone)).to be_nil
    expect(frame_for(kept)).to be_present
  end

  describe "POST /admin/panel/library/:kind/:item_id/images" do
    it "queues a draft for the owner, leaves the item untouched and lands on the item's panel" do
      sign_in_coach(owner)

      perform_enqueued_jobs do
        expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "" } } }
          .to change(ImageGeneration.for_items, :count).by(1)
      end

      generation = ImageGeneration.for_items.sole
      expect(response).to redirect_to("#{base}/recipes/#{recipe.id}/edit#item-image-panel")
      expect(response).to have_http_status(:see_other)
      expect(generation).to have_attributes(sample: recipe, organization: organization, user: owner, status: "succeeded",
                                            review_status: "pending", purpose: "item")
      expect(recipe.reload.image_url).to be_nil

      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("flash.started", name: "Bowl de quinoa"))
      expect(frame_for(generation).at_css("form[action$='/approve']")).to be_present
    end

    it "sends the variation note to the prompt" do
      sign_in_coach(owner)

      post "#{base}/exercises/#{exercise.id}/images", params: { image: { note: "fondo más claro" } }

      generation = ImageGeneration.for_items.sole
      expect(generation.variation_note).to eq("fondo más claro")
      expect(generation.prompt).to include("Variation: fondo más claro")
    end

    it "shows the service's i18n error and queues nothing (a generation already in progress)" do
      create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: organization)
      sign_in_coach(owner)

      expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "" } } }
        .not_to change(ImageGeneration, :count)

      expect(response).to redirect_to("#{base}/recipes/#{recipe.id}/edit#item-image-panel")
      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.generation_in_progress"))
    end

    it "refuses a note longer than 200 characters" do
      sign_in_coach(owner)

      expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "x" * 201 } } }
        .not_to change(ImageGeneration, :count)

      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.invalid_note"))
    end

    it "says there is no style when the organization and the catalog have none" do
      recipe_style.destroy!
      sign_in_coach(owner)

      post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "" } }

      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.no_style"))
    end

    it "stops over the monthly image budget" do
      allow(Images::Config).to receive(:price_for).and_return(BigDecimal("0.04"))
      organization.update!(image_monthly_budget_usd: "0.03")
      sign_in_coach(owner)

      expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "" } } }
        .not_to change(ImageGeneration, :count)

      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.quota_exceeded"))
    end

    it "is a 403 page for an assistant over a published item, queuing nothing" do
      sign_in_coach(assistant)

      expect { post "#{base}/exercises/#{exercise.id}/images", params: { image: { note: "" } } }
        .not_to change(ImageGeneration, :count)

      expect(response).to have_http_status(:forbidden)
      expect(page.at_css("h1").text).to eq(I18n.t("backoffice.panel.forbidden.title"))
    end

    it "lets an assistant generate for a draft" do
      draft = create(:exercise, :private_item, :draft, organization: organization)
      sign_in_coach(assistant)

      expect { post "#{base}/exercises/#{draft.id}/images", params: { image: { note: "" } } }
        .to change(ImageGeneration.for_items, :count).by(1)
      expect(response).to have_http_status(:see_other)
    end

    it "is a 403 for a published global item and a 404 for a global draft or another organization's item" do
      global = create(:recipe, name: "Global")
      global_draft = create(:recipe, :draft)
      foreign = create(:recipe, :private_item, organization: other_organization)
      sign_in_coach(owner)

      post "#{base}/recipes/#{global.id}/images", params: { image: { note: "" } }
      expect(response).to have_http_status(:forbidden)
      post "#{base}/recipes/#{global_draft.id}/images", params: { image: { note: "" } }
      expect(response).to have_http_status(:not_found)
      post "#{base}/recipes/#{foreign.id}/images", params: { image: { note: "" } }
      expect(response).to have_http_status(:not_found)
      expect(ImageGeneration.for_items).to be_none
    end

    it "is a 404 for a kind that doesn't exist, and for a recipe id under exercises" do
      sign_in_coach(owner)

      post "#{base}/foods/#{recipe.id}/images"
      expect(response).to have_http_status(:not_found)
      post "#{base}/exercises/#{recipe.id}/images"
      expect(response).to have_http_status(:not_found)
    end

    it "sends an anonymous visitor to the login" do
      post "#{base}/recipes/#{recipe.id}/images"

      expect(response).to redirect_to("/admin/sign_in")
      expect(ImageGeneration).not_to exist
    end
  end

  describe "GET /admin/panel/library/images/:id (the polling card)" do
    it "renders only the card in a Turbo Frame request" do
      generation = draft_for(recipe)
      sign_in_coach(coach)

      get "#{base}/images/#{generation.id}", headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(generation) }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("nav, h1")).to be_nil
      expect(frame_for(generation).at_css("[data-ai-generation-status]").text).to eq(I18n.t("images.review_statuses.pending"))
    end

    it "renders the page with a back link in a normal request" do
      generation = draft_for(recipe)
      sign_in_coach(coach)

      get "#{base}/images/#{generation.id}"

      expect(page.at_css("h1").text).to eq(t("show.title"))
      expect(page.at_css("a.panel-back")["href"]).to eq("#{base}/recipes/#{recipe.id}/edit#item-image-panel")
    end

    it "shows a failed generation's reason" do
      generation = create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: organization,
                                                    status: "failed", error_code: "provider_error")
      sign_in_coach(coach)

      get "#{base}/images/#{generation.id}"

      expect(page.at_css("[data-item-image-error]").text).to eq(I18n.t("images.error_codes.provider_error"))
    end

    it "is a 404 for another organization's generation, a preview and staff's global one" do
      foreign_item = create(:recipe, :private_item, organization: other_organization)
      foreign_style = create(:image_style, :active, organization: other_organization)
      foreign = create(:image_generation, :pending_draft, image_style: foreign_style, sample: foreign_item,
                                                          organization: other_organization)
      preview = create(:image_generation, image_style: recipe_style, sample: recipe, organization: organization)
      global = create(:image_generation, :pending_draft, image_style: create(:image_style, :global, :active),
                                                         sample: create(:recipe), organization: nil)
      sign_in_coach(owner)

      [ foreign, preview, global ].each do |generation|
        get "#{base}/images/#{generation.id}"
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "approving and discarding" do
    let!(:draft) { draft_for(recipe) }

    it "lets the owner approve: the item gets the image as AI and the old drafts are discarded" do
      other_draft = draft_for(recipe)
      sign_in_coach(owner)

      post "#{base}/images/#{draft.id}/approve"

      expect(response).to redirect_to("#{base}/recipes/#{recipe.id}/edit#item-image-panel")
      expect(draft.reload.review_status).to eq("approved")
      expect(other_draft.reload.review_status).to eq("discarded")
      expect(recipe.reload).to have_attributes(image_origin: "ai")
      expect(recipe.image_url).to include("/rails/active_storage/blobs/")
      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("flash.approved", name: "Bowl de quinoa"))
      expect(page.at_css("[data-item-image-current] img")["src"]).to eq(recipe.image_url)
    end

    it "asks to confirm only when the item already has an image" do
      sign_in_coach(owner)
      get "#{base}/recipes/#{recipe.id}/edit"
      expect(frame_for(draft).at_css("form[data-turbo-confirm]")).to be_nil

      recipe.update!(image_url: "https://example.com/old.jpg", image_origin: "stock")
      get "#{base}/recipes/#{recipe.id}/edit"
      expect(frame_for(draft).at_css("form[data-turbo-confirm]")["data-turbo-confirm"]).to include("Bowl de quinoa")
    end

    it "lets the owner discard: the item keeps its image" do
      recipe.update!(image_url: "https://example.com/old.jpg", image_origin: "stock")
      sign_in_coach(owner)

      post "#{base}/images/#{draft.id}/discard", params: { return_to: "drafts" }

      expect(response).to redirect_to("#{base}/images")
      expect(draft.reload.review_status).to eq("discarded")
      expect(recipe.reload.image_url).to eq("https://example.com/old.jpg")
      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("flash.discarded", name: "Bowl de quinoa"))
    end

    it "lets a coach review any item of the organization (who may update it)" do
      owners_recipe = create(:recipe, :private_item, organization: organization, created_by: owner)
      owners_draft = draft_for(owners_recipe)
      sign_in_coach(coach)

      post "#{base}/images/#{draft.id}/approve"
      expect(draft.reload.review_status).to eq("approved")

      post "#{base}/images/#{owners_draft.id}/discard"
      expect(owners_draft.reload.review_status).to eq("discarded")
    end

    it "is a 403 for an assistant over a published item and hides the buttons" do
      sign_in_coach(assistant)

      get "#{base}/images"
      expect(frame_for(draft).at_css("form[action$='/approve']")).to be_nil
      expect(frame_for(draft).at_css("[data-item-image-review-denied]")).to be_present

      post "#{base}/images/#{draft.id}/approve"
      expect(response).to have_http_status(:forbidden)
      post "#{base}/images/#{draft.id}/discard"
      expect(response).to have_http_status(:forbidden)
      expect(draft.reload.review_status).to eq("pending")
    end

    it "shows the not-reviewable error when it was already reviewed" do
      sign_in_coach(owner)
      post "#{base}/images/#{draft.id}/discard"

      post "#{base}/images/#{draft.id}/approve"

      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.not_reviewable"))
      expect(recipe.reload.image_url).to be_nil
    end

    it "is a 404 across organizations" do
      foreign_item = create(:recipe, :private_item, organization: other_organization)
      foreign = create(:image_generation, :pending_draft, image_style: create(:image_style, :active, organization: other_organization),
                                                          sample: foreign_item, organization: other_organization)
      sign_in_coach(owner)

      post "#{base}/images/#{foreign.id}/approve"
      expect(response).to have_http_status(:not_found)
      post "#{base}/images/#{foreign.id}/discard"
      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.review_status).to eq("pending")
      expect(foreign_item.reload.image_url).to be_nil
    end

    it "sends an anonymous visitor to the login" do
      post "#{base}/images/#{draft.id}/approve"

      expect(response).to redirect_to("/admin/sign_in")
      expect(draft.reload.review_status).to eq("pending")
    end
  end

  describe "GET /admin/panel/library/images (the drafts screen)" do
    it "lists the pending drafts by batch, apart from single ones, with the item's name linked" do
      second = create(:recipe, :private_item, organization: organization, name: "Tortilla")
      batch_id = SecureRandom.uuid
      in_batch = [ recipe, second ].map { |item| draft_for(item, batch_id: batch_id) }
      single = draft_for(exercise)
      discarded = draft_for(create(:recipe, :private_item, organization: organization, name: "Descartada"), review_status: "discarded")
      sign_in_coach(owner)

      get "#{base}/images"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(t("drafts.title"))
      groups = page.css("[data-item-draft-group]")
      expect(groups.map { |group| group["data-item-draft-group"] }).to eq([ batch_id, "none" ])
      expect(groups.first.css("turbo-frame").size).to eq(2)
      expect(groups.first.at_css("h2").text).to include("2")
      in_batch.each { |generation| expect(frame_for(generation)).to be_present }
      expect(frame_for(single).at_css("h4 a")["href"]).to eq("#{base}/exercises/#{exercise.id}/edit#item-image-panel")
      expect(frame_for(discarded)).to be_nil
      expect(page.at_css("#approve-all-drafts").text.squish).to eq(t("drafts.approve_all", count: 3))
      expect(page.at_css("[data-item-draft-group='#{batch_id}'] form[action='#{base}/images/approve_all'] input[name=batch_id]")["value"])
        .to eq(batch_id)
    end

    it "shows the empty state, and no approve-all, without drafts" do
      sign_in_coach(owner)

      get "#{base}/images"

      expect(page.at_css("#item-drafts-empty")).to be_present
      expect(page.at_css("#approve-all-drafts")).to be_nil
    end

    it "polls the progress of generations still running" do
      create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: organization)
      sign_in_coach(owner)

      get "#{base}/images"

      progress = page.at_css("turbo-frame#item-images-progress")
      expect(progress["data-controller"]).to eq("ai-generation-poll")
      expect(progress["data-ai-generation-poll-url-value"]).to eq("#{base}/images/progress")
      expect(progress.at_css("[data-ai-generation-status]").text.squish).to eq(t("progress.running", count: 1))
    end

    it "does not list other organizations' drafts" do
      foreign_item = create(:recipe, :private_item, organization: other_organization, name: "Ajena")
      create(:image_generation, :pending_draft, image_style: create(:image_style, :active, organization: other_organization),
                                                sample: foreign_item, organization: other_organization)
      sign_in_coach(owner)

      get "#{base}/images"

      expect(response.body).not_to include("Ajena")
      expect(page.at_css("#item-drafts-empty")).to be_present
    end

    it "is linked from both library lists with the pending count, and the nav keeps «Biblioteca» active" do
      draft_for(recipe)
      sign_in_coach(owner)

      get "#{base}/recipes"
      link = page.at_css("a#item-image-drafts-link")
      expect(link["href"]).to eq("#{base}/images")
      expect(link.text.squish).to include(t("library.drafts_button"), "1")
      get "#{base}/exercises"
      expect(page.at_css("a#item-image-drafts-link")["href"]).to eq("#{base}/images")

      get "#{base}/images"
      expect(page.at_css("nav a[aria-current=page], a[aria-current=page]")["href"]).to eq("/admin/panel/library/exercises")
    end
  end

  describe "GET /admin/panel/library/images/progress" do
    it "reports what is running and stops polling when nothing is" do
      sign_in_coach(owner)
      get "#{base}/images/progress"
      expect(page.at_css("[data-ai-generation-finished]")["data-ai-generation-finished"]).to eq("true")
      expect(page.at_css("[data-ai-generation-status]").text.squish).to eq(t("progress.done"))

      create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: organization)
      get "#{base}/images/progress"
      expect(page.at_css("[data-ai-generation-finished]")["data-ai-generation-finished"]).to eq("false")
    end
  end

  describe "POST /admin/panel/library/images/approve_all" do
    it "approves every draft the actor may review, newest first so an item takes its latest" do
      second = create(:recipe, :private_item, organization: organization)
      older = draft_for(recipe, created_at: 2.hours.ago)
      newer = draft_for(recipe)
      other = draft_for(second)
      sign_in_coach(owner)

      post "#{base}/images/approve_all"

      expect(response).to redirect_to("#{base}/images")
      expect(newer.reload.review_status).to eq("approved")
      expect(older.reload.review_status).to eq("discarded")
      expect(other.reload.review_status).to eq("approved")
      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(I18n.t("backoffice.item_images.flash.approved_all", count: 2))
    end

    it "approves only one batch when asked, or the single ones with «none»" do
      batch_id = SecureRandom.uuid
      in_batch = draft_for(recipe, batch_id: batch_id)
      single = draft_for(exercise)
      sign_in_coach(owner)

      post "#{base}/images/approve_all", params: { batch_id: "none" }
      expect(single.reload.review_status).to eq("approved")
      expect(in_batch.reload.review_status).to eq("pending")

      post "#{base}/images/approve_all", params: { batch_id: batch_id }
      expect(in_batch.reload.review_status).to eq("approved")
    end

    it "is a 404 for a malformed batch id" do
      sign_in_coach(owner)

      post "#{base}/images/approve_all", params: { batch_id: "not-a-uuid" }

      expect(response).to have_http_status(:not_found)
    end

    it "skips what an assistant may not review (a published item) and reports it" do
      draft_recipe = create(:recipe, :private_item, :draft, organization: organization)
      own = draft_for(draft_recipe)
      not_theirs = draft_for(recipe)
      sign_in_coach(assistant)

      post "#{base}/images/approve_all"

      expect(own.reload.review_status).to eq("approved")
      expect(not_theirs.reload.review_status).to eq("pending")
      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("backoffice.item_images.flash.approve_skipped", count: 1))
    end

    it "is a 403 for an assistant, approving nothing" do
      draft = draft_for(recipe)
      sign_in_coach(assistant)

      post "#{base}/images/approve_all"

      expect(response).to have_http_status(:forbidden)
      expect(draft.reload.review_status).to eq("pending")
    end

    it "never touches another organization's drafts" do
      foreign_item = create(:recipe, :private_item, organization: other_organization)
      foreign = create(:image_generation, :pending_draft, image_style: create(:image_style, :active, organization: other_organization),
                                                          sample: foreign_item, organization: other_organization)
      sign_in_coach(owner)

      post "#{base}/images/approve_all"

      expect(foreign.reload.review_status).to eq("pending")
      expect(foreign_item.reload.image_url).to be_nil
    end
  end

  describe "the batch action" do
    let!(:no_photo) { create(:recipe, :private_item, organization: organization, name: "Sin foto A") }
    let!(:with_photo) do
      create(:recipe, :private_item, organization: organization, name: "Con foto", image_url: "https://example.com/a.jpg",
                                     image_origin: "stock")
    end
    let(:new_path) { "#{base}/recipes/images/batch/new" }

    # The shared recipe has a photo here, so only «Sin foto A» is a candidate.
    before { recipe.update!(image_url: "https://example.com/bowl.jpg", image_origin: "own") }

    it "is offered in the lists to who may generate" do
      sign_in_coach(owner)

      get "#{base}/recipes", params: { q: "Sin" }

      link = page.at_css("a#item-image-batch-link")
      expect(link["href"]).to eq("#{new_path}?q=Sin")
      expect(link.text.squish).to eq(t("library.batch_button"))
    end

    it "is offered to an assistant too (the estimate narrows it to drafts)" do
      sign_in_coach(assistant)

      get "#{base}/recipes"

      expect(page.at_css("a#item-image-batch-link")).to be_present
    end

    it "shows the estimate: how many, cost, budget and style, nothing queued" do
      allow(Images::Config).to receive(:price_for).and_return(BigDecimal("0.04"))
      organization.update!(image_monthly_budget_usd: "1")
      sign_in_coach(owner)

      get new_path

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(t("batch.title"))
      expect(page.at_css("[data-item-batch-candidates]").text).to eq("1")
      expect(page.at_css("[data-item-batch-will-queue]").text).to eq("1")
      expect(page.at_css("[data-item-batch-cost]").text.squish).to include("0,04").or include("0.04")
      expect(page.at_css("[data-item-batch-budget]").text).to include("1")
      expect(page.text).to include(recipe_style.name)
      form = page.at_css("form[action='#{base}/recipes/images/batch']")
      expect(form.at_css("button").text.squish).to eq(t("batch.confirm", count: 1))
      expect(ImageGeneration.for_items).to be_none
    end

    it "carries the list's filters to the confirmation and the confirm form" do
      sign_in_coach(owner)

      get new_path, params: { q: "Sin foto" }

      expect(page.at_css("[data-item-batch-candidates]").text).to eq("1")
      expect(page.at_css("[data-item-batch-scope]").text).to include(t("batch.scope_filtered"))
      expect(page.at_css("form[action='#{base}/recipes/images/batch?q=Sin+foto']")).to be_present

      get new_path, params: { q: "no existe" }
      expect(page.at_css("[data-item-batch-none]")).to be_present
      expect(page.at_css("#confirm-item-batch")).to be_nil
    end

    it "warns when the batch is capped or the budget falls short" do
      allow(Images::Config).to receive(:price_for).and_return(BigDecimal("0.04"))
      create_list(:recipe, 2, :private_item, organization: organization)
      organization.update!(image_monthly_budget_usd: "0.05")
      stub_const("Images::StartBatch::CAP", 2)
      sign_in_coach(owner)

      get new_path

      expect(page.at_css("[data-item-batch-capped]").text).to include("2", "1")
      expect(page.at_css("[data-item-batch-quota]")).to be_present
      expect(page.at_css("[data-item-batch-will-queue]").text).to eq("1")
    end

    it "says there is no style" do
      recipe_style.update!(active: false)
      sign_in_coach(owner)

      get new_path

      expect(page.at_css("[data-item-batch-no-style]").text).to include(I18n.t("images.errors.no_style"))
      expect(page.at_css("#confirm-item-batch")).to be_nil
    end

    it "queues drafts only for items without photo and lists them as drafts to review" do
      sign_in_coach(owner)

      perform_enqueued_jobs do
        expect { post "#{base}/recipes/images/batch" }.to change(ImageGeneration.for_items, :count).by(1)
      end

      generation = ImageGeneration.for_items.sole
      expect(response).to redirect_to("#{base}/images")
      expect(generation).to have_attributes(sample: no_photo, batch_id: be_present, review_status: "pending")
      expect(with_photo.reload.image_url).to eq("https://example.com/a.jpg")
      expect(no_photo.reload.image_url).to be_nil
      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("flash.batch_started", count: 1))
      expect(frame_for(generation)).to be_present
    end

    it "applies the filters of the list, and leaves out the global catalog" do
      create(:recipe, name: "Global sin foto")
      create(:recipe, :private_item, organization: organization, name: "Otra")
      sign_in_coach(owner)

      expect { post "#{base}/recipes/images/batch", params: { q: "Sin foto" } }.to change(ImageGeneration, :count).by(1)
      expect(ImageGeneration.sole.sample).to eq(no_photo)
    end

    it "for exercises uses its own filters" do
      create(:exercise, :private_item, organization: organization, name: "Remo", sport: "road")
      sign_in_coach(owner)

      post "#{base}/exercises/images/batch", params: { sport: "road" }

      expect(ImageGeneration.for_items.map(&:sample).map(&:name)).to eq([ "Remo" ])
    end

    it "reports what was left out for budget" do
      allow(Images::Config).to receive(:price_for).and_return(BigDecimal("0.04"))
      create(:recipe, :private_item, organization: organization, name: "Sin foto B")
      organization.update!(image_monthly_budget_usd: "0.05")
      sign_in_coach(owner)

      expect { post "#{base}/recipes/images/batch" }.to change(ImageGeneration, :count).by(1)

      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(t("flash.batch_skipped_quota", count: 1))
    end

    it "goes back to the confirmation with the error when the budget allows none" do
      allow(Images::Config).to receive(:price_for).and_return(BigDecimal("0.04"))
      organization.update!(image_monthly_budget_usd: "0.01")
      sign_in_coach(owner)

      expect { post "#{base}/recipes/images/batch" }.not_to change(ImageGeneration, :count)

      expect(response).to redirect_to(new_path)
      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.quota_exceeded"))
    end

    it "gives an assistant only the drafts" do
      draft_item = create(:recipe, :private_item, :draft, organization: organization, name: "Borrador")
      sign_in_coach(assistant)

      post "#{base}/recipes/images/batch"

      expect(ImageGeneration.for_items.map(&:sample)).to eq([ draft_item ])
    end

    it "is a 404 for an unknown kind and sends anonymous visitors to the login" do
      sign_in_coach(owner)
      get "#{base}/foods/images/batch/new"
      expect(response).to have_http_status(:not_found)

      reset!
      get new_path
      expect(response).to redirect_to("/admin/sign_in")
      post "#{base}/recipes/images/batch"
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "never reaches another organization's items" do
      create(:recipe, :private_item, organization: other_organization)
      sign_in_coach(owner)

      post "#{base}/recipes/images/batch"

      expect(ImageGeneration.for_items.map(&:organization_id).uniq).to eq([ organization.id ])
    end
  end

  describe "staff in support mode" do
    let(:admin) { create(:admin) }
    let!(:owner_membership) { create(:membership, :owner, organization: organization) }

    def last_event
      SupportEvent.recent.first
    end

    before do
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "shows the panel and generates as the organization's owner, recording the event" do
      get "#{base}/recipes/#{recipe.id}/edit"
      expect(page.at_css("form#item-image-form")).to be_present

      expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "" } } }
        .to change(SupportEvent, :count).by(1)

      generation = ImageGeneration.for_items.sole
      expect(generation).to have_attributes(user: nil, admin: admin, organization: organization)
      expect(last_event).to have_attributes(admin: admin, organization: organization, action: "create",
                                            resource_type: "ImageGeneration", resource_id: generation.id)
    end

    it "records approving and discarding on the item, and approve-all" do
      first = draft_for(recipe)
      second = draft_for(exercise)

      post "#{base}/images/#{first.id}/approve"
      expect(recipe.reload.image_origin).to eq("ai")
      expect(last_event).to have_attributes(action: "update", resource_type: "Recipe", resource_id: recipe.id)

      post "#{base}/images/#{second.id}/discard"
      expect(last_event).to have_attributes(action: "update", resource_type: "Exercise", resource_id: exercise.id)

      third = draft_for(create(:recipe, :private_item, organization: organization))
      expect { post "#{base}/images/approve_all" }.to change(SupportEvent, :count).by(1)
      expect(third.reload.review_status).to eq("approved")
    end

    it "records nothing for a refused action or a batch that queued nothing" do
      create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: organization)

      expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "" } } }.not_to change(SupportEvent, :count)
      expect { post "#{base}/recipes/images/batch" }.not_to change(SupportEvent, :count)
      expect { post "#{base}/images/approve_all" }.not_to change(SupportEvent, :count)
    end

    it "records the batch with its first draft" do
      create(:recipe, :private_item, organization: organization, name: "Sin foto")

      expect { post "#{base}/recipes/images/batch" }.to change(SupportEvent, :count).by(1)

      expect(last_event).to have_attributes(action: "create", resource_type: "ImageGeneration")
    end

    it "keeps another organization's items out of reach (404)" do
      foreign = create(:recipe, :private_item, organization: other_organization)

      post "#{base}/recipes/#{foreign.id}/images"

      expect(response).to have_http_status(:not_found)
      expect(ImageGeneration).not_to exist
    end
  end

  describe "a user without a membership" do
    it "cannot open the coach panel at all" do
      athlete = create(:user)

      post "/admin/sign_in", params: { admin: { email: athlete.email, password: "password123" } }
      get "#{base}/images"

      expect(response).to redirect_to("/admin/sign_in")
    end
  end
end

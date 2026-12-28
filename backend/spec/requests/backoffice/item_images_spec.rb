# frozen_string_literal: true

require "rails_helper"

# AI images of the global recipes and exercises for staff (NUTRI-058): the
# «Imagen con IA» panel on the catalog edit screens, the batch action of the
# catalog lists and the «Borradores de imagen» screen, with the global style
# and no monthly budget. Only the global catalog is reachable (an
# organization's item or draft is 404); coaches never see these screens.
RSpec.describe "Staff item images", type: :request do
  include ActiveJob::TestHelper

  let(:admin) { create(:admin) }
  let(:organization) { create(:organization) }
  let!(:recipe_style) { create(:image_style, :global, :active) }
  let!(:exercise_style) { create(:image_style, :global, :active, :exercise) }
  let!(:recipe) { create(:recipe, name: "Bowl global") }
  let!(:exercise) { create(:exercise, name: "Press global") }
  let(:base) { "/admin" }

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
                                              sample: item, organization: nil, **attributes)
  end

  def frame_for(generation)
    page.at_css("turbo-frame##{ActionView::RecordIdentifier.dom_id(generation)}")
  end

  # Staff are signed in unless a group is tagged `anonymous`.
  before { sign_in admin, scope: :admin unless self.class.metadata[:anonymous] }

  describe "the «Imagen con IA» panel on the catalog edit screens" do
    it "shows the global style, an unlimited budget and the form, for recipes and exercises" do
      [ [ recipe, "#{base}/recipes/#{recipe.id}/edit", recipe_style ],
        [ exercise, "#{base}/exercises/#{exercise.id}/edit", exercise_style ] ].each do |item, path, style|
        get path

        expect(response).to have_http_status(:ok)
        panel = page.at_css("section#item-image-panel")
        expect(panel.at_css("[data-item-image-style]").text).to eq(style.name)
        expect(panel.at_css("[data-item-image-budget]").text.squish).to eq(t("panel.unlimited"))
        expect(panel.at_css("form#item-image-form")["action"])
          .to eq("#{base}/#{item.class.name.downcase.pluralize}/#{item.id}/images")
      end
    end

    it "explains the missing global style" do
      recipe_style.update!(active: false)

      get "#{base}/recipes/#{recipe.id}/edit"

      expect(page.at_css("[data-item-image-no-style]")).to be_present
      expect(page.at_css("form#item-image-form")).to be_nil
    end

    it "is a 404 for an organization's item" do
      get "#{base}/recipes/#{create(:recipe, :private_item, organization: organization).id}/edit"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /admin/:kind/:item_id/images" do
    it "queues a global draft, runs it and leaves the item untouched" do
      perform_enqueued_jobs do
        expect { post "#{base}/recipes/#{recipe.id}/images", params: { image: { note: "más color" } } }
          .to change(ImageGeneration.for_items, :count).by(1)
      end

      generation = ImageGeneration.for_items.sole
      expect(response).to redirect_to("#{base}/recipes/#{recipe.id}/edit#item-image-panel")
      expect(generation).to have_attributes(sample: recipe, organization: nil, admin: admin, user: nil, status: "succeeded",
                                            review_status: "pending", variation_note: "más color")
      expect(recipe.reload.image_url).to be_nil
      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("flash.started", name: "Bowl global"))
      expect(frame_for(generation).at_css("form[action='#{base}/item_images/#{generation.id}/approve']")).to be_present
    end

    it "shows the service's error (a generation already in progress)" do
      create(:image_generation, :item, image_style: exercise_style, sample: exercise, organization: nil)

      expect { post "#{base}/exercises/#{exercise.id}/images" }.not_to change(ImageGeneration, :count)

      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("images.errors.generation_in_progress"))
    end

    it "is a 404 for an organization's item, a recipe id under exercises and an unknown kind" do
      private_recipe = create(:recipe, :private_item, organization: organization)

      post "#{base}/recipes/#{private_recipe.id}/images"
      expect(response).to have_http_status(:not_found)
      post "#{base}/exercises/#{recipe.id}/images"
      expect(response).to have_http_status(:not_found)
      post "#{base}/foods/#{recipe.id}/images"
      expect(response).to have_http_status(:not_found)
      expect(ImageGeneration).not_to exist
    end
  end

  describe "approving, discarding and the drafts screen" do
    let!(:draft) { draft_for(recipe) }

    it "approves a draft: the global item gets the AI image" do
      post "#{base}/item_images/#{draft.id}/approve"

      expect(response).to redirect_to("#{base}/recipes/#{recipe.id}/edit#item-image-panel")
      expect(draft.reload.review_status).to eq("approved")
      expect(recipe.reload).to have_attributes(image_origin: "ai")
      expect(recipe.image_url).to include("/rails/active_storage/blobs/")
    end

    it "discards a draft and keeps the item's image" do
      recipe.update!(image_url: "https://example.com/old.jpg", image_origin: "stock")

      post "#{base}/item_images/#{draft.id}/discard", params: { return_to: "drafts" }

      expect(response).to redirect_to("#{base}/item_images")
      expect(draft.reload.review_status).to eq("discarded")
      expect(recipe.reload.image_url).to eq("https://example.com/old.jpg")
    end

    it "lists the global drafts by batch with approve all, never an organization's" do
      batch_id = SecureRandom.uuid
      second = draft_for(exercise, batch_id: batch_id)
      private_item = create(:recipe, :private_item, organization: organization, name: "Ajena")
      create(:image_generation, :pending_draft, image_style: create(:image_style, :active, organization: organization),
                                                sample: private_item, organization: organization)

      get "#{base}/item_images"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(t("drafts.title"))
      expect(page.css("[data-item-draft-group]").map { |group| group["data-item-draft-group"] }).to eq([ batch_id, "none" ])
      expect(frame_for(draft)).to be_present
      expect(frame_for(second)).to be_present
      expect(response.body).not_to include("Ajena")
      expect(page.at_css("#approve-all-drafts").text.squish).to eq(t("drafts.approve_all", count: 2))
    end

    it "approves all the global drafts, or one batch" do
      batch_id = SecureRandom.uuid
      in_batch = draft_for(exercise, batch_id: batch_id)

      post "#{base}/item_images/approve_all", params: { batch_id: batch_id }
      expect(in_batch.reload.review_status).to eq("approved")
      expect(draft.reload.review_status).to eq("pending")

      post "#{base}/item_images/approve_all"
      expect(response).to redirect_to("#{base}/item_images")
      expect(draft.reload.review_status).to eq("approved")
    end

    it "is a 404 for an organization's generation, and for a preview" do
      private_item = create(:recipe, :private_item, organization: organization)
      foreign = create(:image_generation, :pending_draft, image_style: create(:image_style, :active, organization: organization),
                                                          sample: private_item, organization: organization)
      preview = create(:image_generation, image_style: recipe_style, sample: recipe, organization: nil)

      [ foreign, preview ].each do |generation|
        get "#{base}/item_images/#{generation.id}"
        expect(response).to have_http_status(:not_found)
        post "#{base}/item_images/#{generation.id}/approve"
        expect(response).to have_http_status(:not_found)
      end
      expect(foreign.reload.review_status).to eq("pending")
    end

    it "renders the polling card in a Turbo Frame request" do
      running = create(:image_generation, :item, image_style: recipe_style, sample: recipe, organization: nil, status: "running")

      get "#{base}/item_images/#{running.id}", headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(running) }

      card = frame_for(running)
      expect(card["data-ai-generation-poll-url-value"]).to eq("#{base}/item_images/#{running.id}")
      expect(card["data-controller"]).to eq("ai-generation-poll")
    end

    it "reports the progress of what is running" do
      create(:image_generation, :item, image_style: exercise_style, sample: exercise, organization: nil)

      get "#{base}/item_images/progress"

      expect(page.at_css("[data-ai-generation-finished]")["data-ai-generation-finished"]).to eq("false")
    end

    it "keeps «Estilos de imagen» active in the rail" do
      get "#{base}/item_images"

      expect(page.css("a[aria-current=page]").map { |link| link["href"] }).to include("/admin/image_styles")
    end
  end

  describe "the batch action of the catalog lists" do
    let(:new_path) { "#{base}/recipes/images/batch/new" }

    before do
      create(:recipe, name: "Con foto", image_url: "https://example.com/a.jpg", image_origin: "own")
      create(:recipe, :private_item, organization: organization, name: "De una organización")
    end

    it "is offered in both lists, with the drafts link" do
      get "#{base}/recipes", params: { filter: "published" }
      expect(page.at_css("a#item-image-batch-link")["href"]).to eq("#{new_path}?filter=published")
      expect(page.at_css("a#item-image-drafts-link")["href"]).to eq("#{base}/item_images")

      get "#{base}/exercises"
      expect(page.at_css("a#item-image-batch-link")["href"]).to eq("#{base}/exercises/images/batch/new")
    end

    it "shows the estimate over the global catalog without photo, with no limit" do
      get new_path

      expect(page.at_css("[data-item-batch-candidates]").text).to eq("1")
      expect(page.at_css("[data-item-batch-budget]").text.squish).to eq(t("panel.unlimited"))
      expect(page.at_css("[data-item-batch-scope]").text).to include(t("batch.scope_all.staff"))
      expect(page.at_css("form[action='#{base}/recipes/images/batch']")).to be_present
    end

    it "applies the list's filter" do
      create(:recipe, :draft, name: "Borrador global")

      get new_path, params: { filter: "draft" }
      expect(page.at_css("[data-item-batch-candidates]").text).to eq("1")
      expect(page.at_css("form[action='#{base}/recipes/images/batch?filter=draft']")).to be_present

      expect { post "#{base}/recipes/images/batch", params: { filter: "draft" } }.to change(ImageGeneration, :count).by(1)
      expect(ImageGeneration.sole.sample.name).to eq("Borrador global")
    end

    it "queues the global items without photo as drafts and goes to the drafts screen" do
      perform_enqueued_jobs do
        expect { post "#{base}/recipes/images/batch" }.to change(ImageGeneration.for_items, :count).by(1)
      end

      expect(response).to redirect_to("#{base}/item_images")
      generation = ImageGeneration.for_items.sole
      expect(generation).to have_attributes(sample: recipe, organization: nil, review_status: "pending")
      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("flash.batch_started", count: 1))
    end

    it "works for exercises with a sport filter" do
      create(:exercise, name: "Crol", sport: "swimming")

      expect { post "#{base}/exercises/images/batch", params: { filter: "swimming" } }.to change(ImageGeneration, :count).by(1)

      expect(ImageGeneration.for_items.sole.sample.name).to eq("Crol")
    end

    # NUTRI-115
    it "takes the strength exercises for the gym filter, not the gym ones for strength" do
      create(:exercise, name: "Prensa", sport: "gym")
      exercise.update!(name: "Sentadilla", sport: "strength")
      create(:exercise, name: "Crol", sport: "swimming")

      expect { post "#{base}/exercises/images/batch", params: { filter: "strength" } }.to change(ImageGeneration, :count).by(1)
      expect { post "#{base}/exercises/images/batch", params: { filter: "gym" } }.to change(ImageGeneration, :count).by(1)

      expect(ImageGeneration.for_items.map { |generation| generation.sample.name }).to contain_exactly("Sentadilla", "Prensa")
    end

    it "says there is no style" do
      recipe_style.update!(active: false)

      get new_path

      expect(page.at_css("[data-item-batch-no-style]")).to be_present
    end

    it "is a 404 for an unknown kind" do
      get "#{base}/foods/images/batch/new"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "who reaches these screens", :anonymous do
    it "sends anonymous visitors to the staff login, from every route" do
      draft = draft_for(recipe)

      [ [ :get, "#{base}/item_images" ], [ :get, "#{base}/item_images/#{draft.id}" ],
        [ :get, "#{base}/item_images/progress" ], [ :post, "#{base}/item_images/approve_all" ],
        [ :post, "#{base}/item_images/#{draft.id}/approve" ], [ :post, "#{base}/item_images/#{draft.id}/discard" ],
        [ :post, "#{base}/recipes/#{recipe.id}/images" ], [ :get, "#{base}/recipes/images/batch/new" ],
        [ :post, "#{base}/recipes/images/batch" ] ].each do |verb, path|
        public_send(verb, path)
        expect(response).to redirect_to("/admin/sign_in"), "expected #{verb.upcase} #{path} to go to the login"
      end
      expect(draft.reload.review_status).to eq("pending")
    end

    it "sends a coach to their own panel, changing nothing" do
      coach = create(:membership, :owner, organization: organization).user
      sign_in_coach(coach)
      draft = draft_for(recipe)

      [ [ :get, "#{base}/item_images" ], [ :post, "#{base}/item_images/#{draft.id}/approve" ],
        [ :post, "#{base}/recipes/#{recipe.id}/images" ], [ :post, "#{base}/recipes/images/batch" ] ].each do |verb, path|
        public_send(verb, path)
        expect(response).to redirect_to("/admin/panel"), "expected #{verb.upcase} #{path} to go to the panel"
      end
      expect(draft.reload.review_status).to eq("pending")
      expect(recipe.reload.image_url).to be_nil
    end
  end
end

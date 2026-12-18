# frozen_string_literal: true

require "rails_helper"

# Staff AI page (NUTRI-055): generate global content (no organization, no
# quota), follow the last global generations, and publish or discard the
# queued global AI drafts. Only global AI drafts are reachable (→ 404).
RSpec.describe "Staff AI review", type: :request do
  include ActiveJob::TestHelper

  let(:admin) { create(:admin) }
  let(:organization) { create(:organization) }
  let(:base) { "/admin/ai_review" }
  let(:brief) { { kind: "exercise", count: 4, sport: "strength", level: "advanced", equipment: "gym" } }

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
    I18n.t(key, **options)
  end

  def ai_draft(model, **attributes)
    create(model, :draft, ai_origin: { "model" => "fake" }, **attributes)
  end

  context "when signed in as staff" do
    before { sign_in admin, scope: :admin }

    describe "GET /admin/ai_review" do
      it "shows the global generation form without a limit, the last 10 global generations and the queue" do
        create(:ai_usage, organization: nil, input_tokens: 1200, output_tokens: 300)
        create_list(:ai_generation, 11, :global)
        org_generation = create(:ai_generation, organization: organization)
        recipe = ai_draft(:recipe, name: "Gachas IA")
        exercise = ai_draft(:exercise, name: "Remo IA")
        ai_draft(:recipe, name: "Privada IA", organization: organization)
        create(:recipe, :draft, name: "Borrador manual")

        get base

        expect(response).to have_http_status(:ok)
        expect(page.at_css("form#ai-brief-form[action='#{base}/generations']")).to be_present
        expect(page.at_css("#ai-usage").text.squish).to include(t("backoffice.ai.usage.unlimited", used: "1.500"))
        expect(page.at_css("#ai-usage [role=progressbar]")).to be_nil
        frames = page.css("#ai-generations turbo-frame")
        expect(frames.size).to eq(10)
        expect(frames.pluck("id")).not_to include(ActionView::RecordIdentifier.dom_id(org_generation))
        expect(frames.first["data-ai-generation-poll-url-value"]).to start_with("#{base}/generations/")
        queue = page.at_css("#ai-queue").text
        expect(queue).to include("Gachas IA", "Remo IA")
        expect(queue).not_to include("Privada IA", "Borrador manual")
        expect(page.at_css("form[action='#{base}/recipes/#{recipe.id}/publish'] input[name=_method][value=patch]")).to be_present
        expect(page.at_css("form[action='#{base}/exercises/#{exercise.id}'] input[name=_method][value=delete]")).to be_present
        expect(page.at_css("a[href='/admin/recipes/#{recipe.id}/edit']")).to be_present
      end

      it "preselects the kind given in ?kind=" do
        get base, params: { kind: "recipe" }

        expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("recipe")
      end
    end

    describe "POST /admin/ai_review/generations" do
      it "queues a global generation with the admin as author" do
        expect { post "#{base}/generations", params: { brief: brief } }
          .to change(AiGeneration, :count).by(1).and have_enqueued_job(AiGenerationJob)

        expect(AiGeneration.last).to have_attributes(organization_id: nil, admin: admin, user: nil, kind: "exercise",
                                                     count: 4, status: "queued")
        expect(response).to redirect_to("#{base}?kind=exercise")
        follow_redirect!
        expect(response.body).to include(t("backoffice.ai_review.flash.started.exercise", count: 4))
      end

      it "re-renders the page with the brief's errors (422)" do
        expect { post "#{base}/generations", params: { brief: brief.merge(sport: "") } }
          .not_to change(AiGeneration, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(enqueued_jobs).to be_empty
        expect(page.at_css("#brief-sport-error")).to be_present
      end
    end

    describe "GET /admin/ai_review/generations/:id" do
      it "renders a global generation's card (frame only for a frame request)" do
        recipe = ai_draft(:recipe, name: "Gachas IA")
        generation = create(:ai_generation, :global, status: "succeeded", count: 1, item_ids: [ recipe.id ])
        frame_id = ActionView::RecordIdentifier.dom_id(generation)

        get "#{base}/generations/#{generation.id}", headers: { "Turbo-Frame" => frame_id }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("<nav")
        frame = page.at_css("turbo-frame##{frame_id}")
        expect(frame["data-controller"]).to be_nil
        expect(frame.at_css("a[href='/admin/recipes/#{recipe.id}/edit']").text).to include("Gachas IA")
      end

      it "answers 404 for an organization's generation" do
        get "#{base}/generations/#{create(:ai_generation, organization: organization).id}"

        expect(response).to have_http_status(:not_found)
      end
    end

    describe "PATCH /admin/ai_review/:kind/:id/publish" do
      it "publishes a queued global AI draft" do
        recipe = ai_draft(:recipe, name: "Gachas IA")

        patch "#{base}/recipes/#{recipe.id}/publish"

        expect(recipe.reload).to be_published
        expect(response).to redirect_to(base)
        follow_redirect!
        expect(response.body).to include(t("backoffice.ai_review.flash.published", name: "Gachas IA"))
        expect(page.at_css("#ai-queue")).to be_nil
      end

      it "answers 404 for an organization's AI draft, a non-AI draft or an unknown kind" do
        private_draft = ai_draft(:exercise, organization: organization)
        manual = create(:exercise, :draft)

        patch "#{base}/exercises/#{private_draft.id}/publish"
        expect(response).to have_http_status(:not_found)
        patch "#{base}/exercises/#{manual.id}/publish"
        expect(response).to have_http_status(:not_found)
        patch "#{base}/foods/#{manual.id}/publish"
        expect(response).to have_http_status(:not_found)
        expect([ private_draft.reload.status, manual.reload.status ]).to eq(%w[draft draft])
      end
    end

    describe "DELETE /admin/ai_review/:kind/:id" do
      it "discards a queued global AI draft" do
        exercise = ai_draft(:exercise, name: "Remo IA")

        expect { delete "#{base}/exercises/#{exercise.id}" }.to change(Exercise, :count).by(-1)

        expect(response).to redirect_to(base)
        follow_redirect!
        expect(response.body).to include(t("backoffice.ai_review.flash.discarded", name: "Remo IA"))
      end

      it "keeps a draft that is already in use and says why" do
        recipe = ai_draft(:recipe, name: "Gachas IA")
        allow(Library::DestroyItem).to receive(:call).and_return(false)

        expect { delete "#{base}/recipes/#{recipe.id}" }.not_to change(Recipe, :count)

        follow_redirect!
        expect(response.body).to include(t("backoffice.ai_review.flash.in_use", name: "Gachas IA"))
      end
    end
  end

  context "when not staff" do
    it "keeps a coach and anonymous visitors out, changing nothing" do
      recipe = ai_draft(:recipe)
      requests = [
        [ :get, base, {} ],
        [ :post, "#{base}/generations", { brief: brief } ],
        [ :get, "#{base}/generations/#{create(:ai_generation, :global).id}", {} ],
        [ :patch, "#{base}/recipes/#{recipe.id}/publish", {} ],
        [ :delete, "#{base}/recipes/#{recipe.id}", {} ]
      ]

      requests.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to redirect_to("/admin/sign_in"), "#{verb} #{path}"
      end

      coach = create(:membership, :owner, organization: organization).user
      sign_in_coach(coach)
      requests.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to redirect_to("/admin/panel"), "#{verb} #{path}"
      end

      expect(AiGeneration.count).to eq(1)
      expect(recipe.reload).to have_attributes(status: "draft")
    end
  end
end

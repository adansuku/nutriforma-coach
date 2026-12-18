# frozen_string_literal: true

require "rails_helper"

# «Ajustes → Estilos de imagen» of the coach panel (NUTRI-057): the owner
# manages the organization's image styles and previews them on a library
# item with the fake provider (never a real API here). Scope first (another
# organization's style → 404), then ImageStylePolicy (coach/assistant → 403).
RSpec.describe "Coach panel image styles", type: :request do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_organization) { create(:organization) }
  let(:base) { "/admin/panel/settings/image_styles" }

  let(:style_params) do
    { name: "Editorial luminoso", item_kind: "recipe", provider: "fal", model: "fal-ai/flux/dev",
      base_prompt: "Bright editorial food photography, natural light.", negative_prompt: "text, watermark",
      aspect_ratio: "4:3", style_url: "https://example.com/lora.safetensors", seed: "1234", active: "1" }
  end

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

  def frame_for(generation)
    page.at_css("turbo-frame##{ActionView::RecordIdentifier.dom_id(generation)}")
  end

  describe "acceptance" do
    it "lets the owner create a style, launch a preview with the fake provider and see the image in the panel" do
      recipe = create(:recipe, :private_item, organization: organization, name: "Bowl de quinoa")
      sign_in_coach(owner)

      expect { post base, params: { image_style: style_params } }.to change(ImageStyle, :count).by(1)
      style = ImageStyle.last
      expect(style).to have_attributes(organization: organization, created_by: owner, name: "Editorial luminoso",
                                       provider: "fal", model: "fal-ai/flux/dev", aspect_ratio: "4:3", seed: 1234,
                                       active: true)
      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      expect(response).to have_http_status(:see_other)

      follow_redirect!
      expect(page.at_css("[role=status]").text).to include(t("backoffice.image_styles.flash.created", name: style.name))
      expect(page.at_css("select[name='preview[sample_id]'] option[value='#{recipe.id}']").text).to eq("Bowl de quinoa")
      # Tests never reach a real provider: the panel says so before launching.
      expect(page.at_css("[data-image-preview-fallback]").text).to include(t("images.provider_fallback.test_env", key: "FAL_KEY"))
      expect(page.at_css("[data-image-preview-estimate]").text).to include("0 US$")

      perform_enqueued_jobs do
        post "#{base}/#{style.id}/previews", params: { preview: { sample_id: recipe.id } }
      end
      generation = style.image_generations.sole
      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      expect(generation).to have_attributes(status: "succeeded", provider: "fake", model: "fake-v1", user: owner,
                                            organization: organization, sample: recipe, aspect_ratio: "4:3", seed: 1234)
      expect(generation.image).to be_attached

      get "#{base}/#{style.id}/previews/#{generation.id}"
      expect(response).to have_http_status(:ok)
      card = frame_for(generation)
      expect(card["data-controller"]).to be_nil
      expect(card.at_css("[data-ai-generation-status]").text).to eq(t("images.statuses.succeeded"))
      image = card.at_css("img[data-image-preview-image]")
      expect(image["alt"]).to eq(t("backoffice.image_styles.preview.alt", name: "Bowl de quinoa"))

      # The image is really served: the blob redirect lands on a PNG.
      get image["src"]
      follow_redirect!
      expect(response.media_type).to eq("image/png")
      expect(response.body.b).to start_with("\x89PNG".b)

      # The edit page and the index card show it too.
      get "#{base}/#{style.id}/edit"
      expect(frame_for(generation).at_css("img[data-image-preview-image]")).to be_present
      get base
      expect(page.at_css("##{ActionView::RecordIdentifier.dom_id(style)} img[data-image-style-thumb]")).to be_present
    end
  end

  describe "GET index" do
    it "shows the owner's styles, «Se usa ahora» per kind, the active global styles and the month's cost" do
      own = create(:image_style, :active, organization: organization, name: "Mi estilo de recetas")
      create(:image_style, organization: organization, name: "Borrador ejercicios", item_kind: "exercise")
      global_exercise = create(:image_style, :global, :exercise, :active, name: "Global ejercicios")
      create(:image_style, :global, :exercise, name: "Global inactivo")
      create(:image_style, organization: other_organization, name: "Ajeno")
      create(:image_generation, image_style: own, status: "succeeded", estimated_cost_usd: 0.035)
      create(:image_generation, image_style: own, status: "failed", estimated_cost_usd: 0.035)
      sign_in_coach(owner)

      get base

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(t("backoffice.image_styles.index.title.panel"))
      expect(page.css("#image-styles h3").map(&:text)).to contain_exactly("Mi estilo de recetas", "Borrador ejercicios")
      expect(page.at_css("#image-styles-global").text).to include("Global ejercicios")
      expect(page.at_css("#image-styles-global").text).not_to include("Global inactivo")
      expect(page.css("#image-styles-global a")).to be_empty
      expect(response.body).not_to include("Ajeno")
      expect(page.at_css("[data-effective-kind=recipe] [data-effective-source]")["data-effective-source"]).to eq("own")
      expect(page.at_css("[data-effective-kind=recipe]").text).to include("Mi estilo de recetas")
      expect(page.at_css("[data-effective-kind=exercise] [data-effective-source]")["data-effective-source"]).to eq("global")
      expect(page.at_css("[data-effective-kind=exercise]").text).to include(global_exercise.name)
      expect(page.at_css("#image-styles-monthly-cost").text).to include("0,035 US$")
      # «Ajustes» stays the current nav item.
      expect(page.css("nav a[aria-current='page']").pluck("href").uniq).to eq([ "/admin/panel/settings" ])
    end

    it "shows the empty states and «Ninguno» when no style applies" do
      sign_in_coach(owner)

      get base

      expect(page.at_css("#image-styles-empty")).to be_present
      expect(page.css("[data-effective-source=none]").size).to eq(2)
      expect(page.at_css("a[href='#{base}/new?item_kind=exercise']")).to be_present
      expect(page.at_css("#image-styles-global").text).to include(t("backoffice.image_styles.index.global_empty"))
    end
  end

  describe "permissions" do
    %i[coach assistant].each do |role|
      it "answers the 403 page to a #{role} on every action" do
        style = create(:image_style, organization: organization)
        sign_in_coach(public_send(role))

        [ base, "#{base}/new", "#{base}/#{style.id}/edit" ].each do |path|
          get path
          expect(response).to have_http_status(:forbidden), path
          expect(page.at_css("h1").text).to eq(t("backoffice.panel.forbidden.title"))
        end
        expect { post base, params: { image_style: style_params } }.not_to change(ImageStyle, :count)
        expect(response).to have_http_status(:forbidden)
        patch "#{base}/#{style.id}", params: { image_style: { name: "Cambio" } }
        expect(response).to have_http_status(:forbidden)
        expect { delete "#{base}/#{style.id}" }.not_to change(ImageStyle, :count)
        expect(response).to have_http_status(:forbidden)
        expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: create(:recipe).id } } }
          .not_to change(ImageGeneration, :count)
        expect(response).to have_http_status(:forbidden)
        get "#{base}/#{style.id}/previews/#{create(:image_generation, image_style: style).id}"
        expect(response).to have_http_status(:forbidden)
        expect(style.reload.name).not_to eq("Cambio")
      end
    end

    it "answers 404 for another organization's style, a global style and their previews" do
      sign_in_coach(owner)

      [ create(:image_style, organization: other_organization), create(:image_style, :global) ].each do |style|
        generation = create(:image_generation, image_style: style)
        get "#{base}/#{style.id}/edit"
        expect(response).to have_http_status(:not_found)
        patch "#{base}/#{style.id}", params: { image_style: { name: "Cambio" } }
        expect(response).to have_http_status(:not_found)
        delete "#{base}/#{style.id}"
        expect(response).to have_http_status(:not_found)
        post "#{base}/#{style.id}/previews", params: { preview: { sample_id: create(:recipe).id } }
        expect(response).to have_http_status(:not_found)
        get "#{base}/#{style.id}/previews/#{generation.id}"
        expect(response).to have_http_status(:not_found)
        expect(style.reload.name).not_to eq("Cambio")
      end
    end

    it "answers 404 for a style of the owner's other organization" do
      create(:membership, :owner, organization: other_organization, user: owner)
      style = create(:image_style, organization: other_organization)
      sign_in_coach(owner)

      get "#{base}/#{style.id}/edit"

      expect(response).to have_http_status(:not_found)
    end

    it "answers 404 for a preview of another style" do
      style = create(:image_style, organization: organization)
      other = create(:image_generation, image_style: create(:image_style, organization: organization))
      sign_in_coach(owner)

      get "#{base}/#{style.id}/previews/#{other.id}"

      expect(response).to have_http_status(:not_found)
    end

    it "sends anonymous visitors to the login" do
      get base
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "keeps an athlete (no membership) out of every action" do
      style = create(:image_style, organization: organization)
      athlete = create(:user)
      post "/admin/sign_in", params: { admin: { email: athlete.email, password: "password123" } }

      [ base, "#{base}/new", "#{base}/#{style.id}/edit",
        "#{base}/#{style.id}/previews/#{create(:image_generation, image_style: style).id}" ].each do |path|
        get path
        expect(response).to redirect_to("/admin/sign_in"), path
      end
      expect { post base, params: { image_style: style_params } }.not_to change(ImageStyle, :count)
      expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: create(:recipe).id } } }
        .not_to change(ImageGeneration, :count)
      expect { delete "#{base}/#{style.id}" }.not_to change(ImageStyle, :count)
    end

    it "never lets the form move a style to another organization or change its author" do
      sign_in_coach(owner)

      post base, params: { image_style: style_params.merge(organization_id: other_organization.id, created_by_id: coach.id) }
      style = ImageStyle.last
      expect(style).to have_attributes(organization: organization, created_by: owner)

      patch "#{base}/#{style.id}", params: { image_style: { organization_id: other_organization.id, created_by_id: coach.id } }
      expect(style.reload).to have_attributes(organization: organization, created_by: owner)
      expect(ImageStyle.where(organization: other_organization)).to be_empty
    end
  end

  describe "Ajustes" do
    it "links «Estilos de imagen» for the owner only" do
      sign_in_coach(owner)
      get "/admin/panel/settings"
      expect(page.at_css("#settings-image-styles a[href='#{base}']")).to be_present

      %i[coach assistant].each do |role|
        sign_in_coach(public_send(role))
        get "/admin/panel/settings"
        expect(response).to have_http_status(:ok)
        expect(page.at_css("#settings-image-styles")).to be_nil, role.to_s
        expect(response.body).not_to include(base)
      end
    end
  end

  describe "form" do
    before { sign_in_coach(owner) }

    it "renders the new form with the defaults and ?item_kind= preselected" do
      get "#{base}/new?item_kind=exercise"

      expect(response).to have_http_status(:ok)
      form = page.at_css("form#image-style-form[action='#{base}'][method=post]")
      expect(form["enctype"]).to eq("multipart/form-data")
      expect(form.at_css("input[name='image_style[item_kind]'][value=exercise]")["checked"]).to be_present
      expect(form.css("select[name='image_style[provider]'] option").pluck("value")).to eq(Images::Config.providers)
      expect(form.at_css("select[name='image_style[provider]'] option[selected]")["value"]).to eq("fal")
      expect(form.css("select[name='image_style[model]'] optgroup").pluck("data-provider")).to eq(Images::Config.providers)
      expect(form.at_css("select[name='image_style[model]'] option[selected]")["value"]).to eq("fal-ai/flux-lora")
      expect(form.css("input[name='image_style[aspect_ratio]']").pluck("value")).to eq(ImageStyle::ASPECT_RATIOS)
      expect(form.at_css("input[type=file][name='image_style[reference_images][]'][multiple]")).to be_present
      expect(form.text).to include(t("backoffice.image_styles.form.hints.reference_images"))
      # No preview before saving.
      expect(page.at_css("#image-style-previews")).to be_nil
    end

    it "answers 422 with the errors for an invalid style" do
      expect do
        post base, params: { image_style: style_params.merge(name: "", model: "gpt-image-1", style_url: "http://insecure") }
      end.not_to change(ImageStyle, :count)

      expect(response).to have_http_status(:unprocessable_content)
      errors = page.at_css("#image-style-errors[role=alert]").text
      expect(errors).to include(ImageStyle.human_attribute_name(:name))
      expect(errors).to include(t("activerecord.errors.models.image_style.attributes.model.inclusion"))
      expect(errors).to include(t("activerecord.errors.models.image_style.attributes.style_url.https_url"))
      expect(page.at_css("input[name='image_style[name]'][aria-invalid=true]")).to be_present
    end

    it "answers 422 on update and keeps the saved name in the header" do
      style = create(:image_style, organization: organization, name: "Guardado")

      patch "#{base}/#{style.id}", params: { image_style: { name: "", seed: "-1" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("h1").text).to eq("Guardado")
      expect(page.at_css("#image-style-errors").text).to include(ImageStyle.human_attribute_name(:seed))
      expect(page.at_css("#image-style-previews")).to be_present
      expect(style.reload.name).to eq("Guardado")
    end

    it "activating a style switches the active one of its kind" do
      previous = create(:image_style, :active, organization: organization, name: "Anterior")
      style = create(:image_style, organization: organization, name: "Nuevo")

      patch "#{base}/#{style.id}", params: { image_style: { active: "1" } }

      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      expect(style.reload).to be_active
      expect(previous.reload).not_to be_active
      get base
      expect(page.at_css("[data-effective-kind=recipe]").text).to include("Nuevo")
    end

    it "adds reference images and removes the ones marked «Quitar»" do
      style = create(:image_style, organization: organization)

      patch "#{base}/#{style.id}", params: { image_style: { reference_images: [ png_upload("uno.png"), png_upload("dos.png") ] } }
      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      expect(style.reload.reference_images.map { |image| image.filename.to_s }).to contain_exactly("uno.png", "dos.png")

      follow_redirect!
      removed = style.reference_images.attachments.find { |attachment| attachment.filename.to_s == "uno.png" }
      expect(page.css("#image-style-references img").size).to eq(2)
      expect(page.at_css("input[type=checkbox][name='image_style[remove_reference_image_ids][]'][value='#{removed.id}']")).to be_present

      patch "#{base}/#{style.id}", params: { image_style: { remove_reference_image_ids: [ removed.id ] } }
      expect(style.reload.reference_images.map { |image| image.filename.to_s }).to eq([ "dos.png" ])
    end

    it "deletes a style with its previews" do
      style = create(:image_style, organization: organization, name: "Para borrar")
      create(:image_generation, image_style: style)

      get "#{base}/#{style.id}/edit"
      button = page.at_css("form[action='#{base}/#{style.id}'] input[name=_method][value=delete]")
      expect(button.parent["data-turbo-confirm"]).to eq(t("backoffice.image_styles.edit.delete_confirm", name: "Para borrar"))

      expect { delete "#{base}/#{style.id}" }.to change(ImageStyle, :count).by(-1).and change(ImageGeneration, :count).by(-1)
      expect(response).to redirect_to(base)
      follow_redirect!
      expect(page.at_css("[role=status]").text).to eq(t("backoffice.image_styles.flash.destroyed", name: "Para borrar"))
    end
  end

  describe "with item images of the style (NUTRI-058)" do
    let(:style) { create(:image_style, organization: organization, name: "En uso") }
    let!(:item_image) { create(:image_generation, :pending_draft, image_style: style, estimated_cost_usd: "0.04") }

    before { sign_in_coach(owner) }

    it "keeps them out of the previews, the thumbnails and the previews' cost" do
      get base
      expect(page.at_css("#image-styles-monthly-cost").text).not_to include("0,04")
      expect(page.css("#image-styles img")).to be_empty

      get "#{base}/#{style.id}/edit"
      expect(page.at_css("##{ActionView::RecordIdentifier.dom_id(item_image)}")).to be_nil

      get "#{base}/#{style.id}/previews/#{item_image.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "refuses to delete it and says to deactivate it instead" do
      expect { delete "#{base}/#{style.id}" }.not_to change(ImageStyle, :count)

      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(t("backoffice.image_styles.flash.in_use", name: "En uso"))
    end
  end

  describe "previews" do
    let(:style) { create(:image_style, organization: organization) }
    let!(:recipe) { create(:recipe, :private_item, organization: organization, name: "Tostada") }

    before { sign_in_coach(owner) }

    it "offers up to 100 library items of the style's kind, by name, and the estimated cost" do
      create(:recipe, name: "Avena global")
      create(:recipe, :draft, name: "Borrador global")
      create(:recipe, :private_item, organization: other_organization, name: "Receta ajena")
      create(:exercise, name: "Sentadilla")

      get "#{base}/#{style.id}/edit"

      expect(page.css("select[name='preview[sample_id]'] option").map(&:text)).to eq([ "Avena global", "Tostada" ])
      expect(page.at_css("[data-image-preview-runs-with]").text).to eq("#{t('images.providers.fake')} · fake-v1")
      expect(page.at_css("form#image-preview-form")["action"]).to eq("#{base}/#{style.id}/previews")
    end

    it "shows an empty state when the library has no item of the kind" do
      exercise_style = create(:image_style, :exercise, organization: organization)

      get "#{base}/#{exercise_style.id}/edit"

      expect(page.at_css("#image-preview-no-samples").text).to eq(t("backoffice.image_styles.preview.no_samples.panel.exercise"))
      expect(page.at_css("form#image-preview-form")).to be_nil
    end

    it "renders a queued preview as a card that polls every 3 s, only the frame for a frame request" do
      post "#{base}/#{style.id}/previews", params: { preview: { sample_id: recipe.id } }
      generation = style.image_generations.sole
      expect(generation).to have_attributes(status: "queued", provider: "fake", user: owner)
      expect(ImagePreviewJob).to have_been_enqueued.with(generation.id)

      get "#{base}/#{style.id}/previews/#{generation.id}", headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(generation) }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("<nav")
      frame = frame_for(generation)
      expect(frame["data-controller"]).to eq("ai-generation-poll")
      expect(frame["data-ai-generation-poll-url-value"]).to eq("#{base}/#{style.id}/previews/#{generation.id}")
      expect(frame["data-ai-generation-poll-interval-value"]).to be_nil
      expect(frame.at_css("[data-ai-generation-finished='false']")).to be_present
      expect(frame.at_css("[data-ai-generation-status]").text).to eq(t("images.statuses.queued"))
      expect(frame.at_css(".image-preview-shimmer")).to be_present
    end

    it "shows the error when a preview of the style is already running" do
      create(:image_generation, image_style: style, status: "running")

      expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: recipe.id } } }
        .not_to change(ImageGeneration, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#image-preview-error[role=alert]").text).to eq(t("images.errors.preview_in_progress"))
      expect(page.at_css("select[name='preview[sample_id]'] option[selected]")["value"]).to eq(recipe.id)
    end

    it "refuses a sample outside the library or of another kind" do
      [ create(:recipe, :private_item, organization: other_organization), create(:exercise) ].each do |sample|
        post "#{base}/#{style.id}/previews", params: { preview: { sample_id: sample.id } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(page.at_css("#image-preview-error").text).to eq(t("images.errors.sample_not_found"))
      end
      expect(ImageGeneration.count).to eq(0)
    end

    it "shows a failed preview with its reason and the last 6 previews only" do
      failed = create(:image_generation, image_style: style, status: "failed", error_code: "provider_error",
                                         created_at: 1.minute.ago)
      create_list(:image_generation, 6, image_style: style, status: "succeeded", created_at: 2.minutes.ago)

      get "#{base}/#{style.id}/edit"

      expect(page.css("#image-previews > li").size).to eq(6)
      expect(frame_for(failed).at_css("[data-image-preview-error]").text).to eq(t("images.error_codes.provider_error"))
    end
  end

  describe "support mode" do
    let(:admin) { create(:admin) }

    # uuid ids: the last one by time.
    def last_event
      SupportEvent.order(:created_at).last
    end

    before do
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "works as the owner and audits every write" do
      recipe = create(:recipe, :private_item, organization: organization)

      get base
      expect(response).to have_http_status(:ok)

      expect { post base, params: { image_style: style_params } }.to change(SupportEvent, :count).by(1)
      style = ImageStyle.last
      expect(style).to have_attributes(organization: organization, created_by: nil)
      expect(last_event).to have_attributes(action: "create", resource_type: "ImageStyle", resource_id: style.id,
                                                   organization_id: organization.id, admin_id: admin.id)

      expect { patch "#{base}/#{style.id}", params: { image_style: { name: "Soporte" } } }.to change(SupportEvent, :count).by(1)
      expect(last_event).to have_attributes(action: "update", resource_id: style.id)

      expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: recipe.id } } }
        .to change(SupportEvent, :count).by(1)
      generation = style.image_generations.sole
      expect(generation).to have_attributes(user: nil, admin: admin)
      expect(last_event).to have_attributes(action: "create", resource_type: "ImageGeneration", resource_id: generation.id)

      # A refused preview (one already running) leaves no event.
      expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: recipe.id } } }
        .not_to change(SupportEvent, :count)
      expect(response).to have_http_status(:unprocessable_content)

      expect { delete "#{base}/#{style.id}" }.to change(SupportEvent, :count).by(1)
      expect(last_event).to have_attributes(action: "destroy", resource_id: style.id)
    end

    it "reaches only the supported organization's styles: another one's and the global ones are 404" do
      [ create(:image_style, organization: other_organization), create(:image_style, :global) ].each do |style|
        generation = create(:image_generation, image_style: style)

        get "#{base}/#{style.id}/edit"
        expect(response).to have_http_status(:not_found)
        patch "#{base}/#{style.id}", params: { image_style: { name: "Soporte" } }
        expect(response).to have_http_status(:not_found)
        expect { delete "#{base}/#{style.id}" }.not_to change(ImageStyle, :count)
        expect(response).to have_http_status(:not_found)
        expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: create(:recipe).id } } }
          .not_to change(ImageGeneration, :count)
        expect(response).to have_http_status(:not_found)
        get "#{base}/#{style.id}/previews/#{generation.id}"
        expect(response).to have_http_status(:not_found)
        expect(style.reload.name).not_to eq("Soporte")
      end
      # Only the «enter» of the support session: nothing written, nothing audited.
      expect(SupportEvent.pluck(:action)).to eq([ "enter" ])
    end
  end
end

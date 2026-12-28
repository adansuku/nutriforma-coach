# frozen_string_literal: true

require "rails_helper"

# Staff «Estilos de imagen» (NUTRI-057): any signed-in Admin manages the
# global image styles and previews them on a global catalog item with the
# fake provider. An organization's style is out of reach (404); coaches and
# anonymous visitors never see these pages.
RSpec.describe "Staff image styles", type: :request do
  include ActiveJob::TestHelper

  let(:admin) { create(:admin) }
  let(:organization) { create(:organization) }
  let(:base) { "/admin/image_styles" }
  let(:style_params) do
    { name: "Estudio blanco", item_kind: "exercise", provider: "openai", model: "gpt-image-1",
      base_prompt: "Clean studio photo of an athlete training.", aspect_ratio: "1:1", active: "1" }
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

  context "when signed in as staff" do
    before { sign_in admin, scope: :admin }

    it "lists the global styles only, «Se usa ahora» and the month's cost, with its nav item current" do
      active = create(:image_style, :global, :active, name: "Global recetas")
      create(:image_style, organization: organization, name: "De una organización")
      create(:image_generation, image_style: active, organization: nil, status: "succeeded", estimated_cost_usd: 0.04)

      get base

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(t("backoffice.image_styles.index.title.staff"))
      expect(page.css("#image-styles h3").map(&:text)).to eq([ "Global recetas" ])
      expect(response.body).not_to include("De una organización")
      expect(page.at_css("#image-styles-global")).to be_nil
      expect(page.at_css("[data-effective-kind=recipe] [data-effective-source]")["data-effective-source"]).to eq("global_staff")
      expect(page.at_css("[data-effective-kind=exercise] [data-effective-source]")["data-effective-source"]).to eq("none")
      expect(page.at_css("#image-styles-monthly-cost").text).to include("0,04 US$")
      expect(page.css("nav a[aria-current='page']").pluck("href").uniq).to eq([ base ])
      expect(page.css("nav a").map { |link| link.text.strip }).to include(t("backoffice.rail.image_styles"))
    end

    it "creates a global style, previews it on a catalog item and shows the image" do
      exercise = create(:exercise, name: "Sentadilla goblet")
      create(:exercise, :private_item, organization: organization, name: "Ejercicio privado")

      expect { post base, params: { image_style: style_params } }.to change(ImageStyle.global, :count).by(1)
      style = ImageStyle.global.last
      expect(style).to have_attributes(created_by: nil, provider: "openai", model: "gpt-image-1", active: true)
      expect(response).to redirect_to("#{base}/#{style.id}/edit")

      follow_redirect!
      expect(page.css("select[name='preview[sample_id]'] option").map(&:text)).to eq([ "Sentadilla goblet" ])
      expect(page.at_css("[data-image-preview-fallback]").text).to include(t("images.provider_fallback.test_env"))

      perform_enqueued_jobs do
        post "#{base}/#{style.id}/previews", params: { preview: { sample_id: exercise.id } }
      end
      generation = style.image_generations.sole
      expect(generation).to have_attributes(status: "succeeded", organization: nil, admin: admin, user: nil, aspect_ratio: "1:1")
      expect(response).to redirect_to("#{base}/#{style.id}/edit")

      get "#{base}/#{style.id}/previews/#{generation.id}", headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(generation) }
      expect(response).to have_http_status(:ok)
      expect(frame_for(generation).at_css("img[data-image-preview-image]")).to be_present
    end

    it "answers 422 with the errors for an invalid style" do
      expect { post base, params: { image_style: style_params.merge(base_prompt: "", aspect_ratio: "2:1") } }
        .not_to change(ImageStyle, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#image-style-errors").text).to include(ImageStyle.human_attribute_name(:base_prompt))
    end

    it "updates, activates and deletes a global style" do
      previous = create(:image_style, :global, :active)
      style = create(:image_style, :global, name: "Viejo")

      get "#{base}/#{style.id}/edit"
      expect(page.at_css("form#image-style-form[action='#{base}/#{style.id}']")).to be_present

      patch "#{base}/#{style.id}", params: { image_style: { name: "Nuevo", active: "1" } }
      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      expect(style.reload).to have_attributes(name: "Nuevo", active: true)
      expect(previous.reload).not_to be_active

      expect { delete "#{base}/#{style.id}" }.to change(ImageStyle, :count).by(-1)
      expect(response).to redirect_to(base)
    end

    it "keeps a global style that drew item images, with the reason" do
      style = create(:image_style, :global, name: "En uso")
      create(:image_generation, :pending_draft, image_style: style, organization: nil)

      expect { delete "#{base}/#{style.id}" }.not_to change(ImageStyle, :count)

      expect(response).to redirect_to("#{base}/#{style.id}/edit")
      follow_redirect!
      expect(page.at_css("[role=alert]").text).to include(I18n.t("backoffice.image_styles.flash.in_use", name: "En uso"))
    end

    it "shows the error when a preview is already running" do
      style = create(:image_style, :global)
      create(:image_generation, image_style: style, organization: nil, status: "queued")

      post "#{base}/#{style.id}/previews", params: { preview: { sample_id: create(:recipe).id } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#image-preview-error").text).to eq(t("images.errors.preview_in_progress"))
    end

    it "answers 404 for an organization's style and its previews" do
      style = create(:image_style, organization: organization)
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

  it "keeps coaches and anonymous visitors out" do
    style = create(:image_style, :global)

    get base
    expect(response).to redirect_to("/admin/sign_in")

    sign_in_coach(create(:membership, :owner, organization: organization).user)
    get base
    expect(response).to redirect_to("/admin/panel")
    expect { post base, params: { image_style: style_params } }.not_to change(ImageStyle, :count)
    expect { delete "#{base}/#{style.id}" }.not_to change(ImageStyle, :count)
    get "#{base}/#{style.id}/edit"
    expect(response).to redirect_to("/admin/panel")
    expect { patch "#{base}/#{style.id}", params: { image_style: { name: "Cambio" } } }
      .not_to(change { style.reload.name })
    expect { post "#{base}/#{style.id}/previews", params: { preview: { sample_id: create(:exercise).id } } }
      .not_to change(ImageGeneration, :count)
    get "#{base}/#{style.id}/previews/#{create(:image_generation, image_style: style).id}"
    expect(response).to redirect_to("/admin/panel")
  end

  it "keeps a style created by staff global, whatever organization the form claims" do
    sign_in admin, scope: :admin

    post base, params: { image_style: style_params.merge(organization_id: organization.id) }
    style = ImageStyle.last
    expect(style).to have_attributes(organization_id: nil, created_by_id: nil)

    patch "#{base}/#{style.id}", params: { image_style: { organization_id: organization.id } }
    expect(style.reload.organization_id).to be_nil
  end
end

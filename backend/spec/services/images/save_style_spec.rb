# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::SaveStyle do
  let(:organization) { create(:organization) }
  let(:params) do
    { name: "Marca cálida", item_kind: "recipe", provider: "fal", model: "fal-ai/flux/dev",
      base_prompt: "Warm food photography", negative_prompt: "", aspect_ratio: "4:3", style_url: "", seed: "" }
  end

  def save(style = ImageStyle.new(organization: organization), **overrides)
    described_class.call(style: style, params: params.merge(overrides))
  end

  it "creates a style, blanking empty optional fields" do
    result = save

    expect(result).to be_success
    expect(result.style.reload).to have_attributes(name: "Marca cálida", model: "fal-ai/flux/dev", aspect_ratio: "4:3",
                                                   negative_prompt: nil, style_url: nil, seed: nil, active: false,
                                                   organization: organization)
  end

  it "ignores attributes outside the form (organization, author)" do
    other = create(:organization)

    style = save(organization_id: other.id, created_by_id: create(:user).id).style

    expect(style.reload).to have_attributes(organization: organization, created_by: nil)
  end

  it "returns the i18n errors and saves nothing when invalid" do
    result = save(name: "", model: "gpt-image-1")

    expect(result).not_to be_success
    expect(result.style.errors.full_messages).to include("El modelo no está disponible para este proveedor")
    expect(ImageStyle.count).to eq(0)
  end

  it "saved as active, deactivates the previous active style of the same organization and kind" do
    previous = create(:image_style, :active, organization: organization)
    other_kind = create(:image_style, :active, :exercise, organization: organization)
    other_org = create(:image_style, :active)
    global = create(:image_style, :global, :active)

    result = save(active: true)

    expect(result).to be_success
    expect(result.style.reload).to be_active
    expect(previous.reload).not_to be_active
    expect([ other_kind, other_org, global ].map { |style| style.reload.active }).to all(be(true))
  end

  it "switches the active global style only among global styles" do
    previous = create(:image_style, :global, :active)
    own = create(:image_style, :active, organization: organization)

    result = save(ImageStyle.new, active: true)

    expect(result.style.reload).to have_attributes(organization_id: nil, active: true)
    expect(previous.reload).not_to be_active
    expect(own.reload).to be_active
  end

  it "re-activating an existing style keeps it active and turns the other off" do
    style = create(:image_style, organization: organization)
    previous = create(:image_style, :active, organization: organization)

    expect(save(style, active: "1")).to be_success
    expect(style.reload).to be_active
    expect(previous.reload).not_to be_active
    expect(save(style, active: "1", name: "Renamed")).to be_success
    expect(style.reload).to have_attributes(active: true, name: "Renamed")
  end

  it "keeps the previous active style when the new one is invalid" do
    previous = create(:image_style, :active, organization: organization)

    result = save(active: true, base_prompt: "")

    expect(result).not_to be_success
    expect(previous.reload).to be_active
  end

  describe "reference images" do
    it "appends uploads to the kept images and drops the removed ones" do
      style = save(reference_images: [ png_upload("a.png"), png_upload("b.png") ]).style
      removed = style.reference_images.attachments.find { |attachment| attachment.filename.to_s == "a.png" }

      result = save(style.reload, reference_images: [ png_upload("c.png") ], remove_reference_image_ids: [ removed.id ])

      expect(result).to be_success
      expect(style.reload.reference_images.map { |image| image.filename.to_s }).to contain_exactly("b.png", "c.png")
      expect(ActiveStorage::Attachment.where(id: removed.id)).to be_empty
    end

    it "never removes another style's image, whatever attachment ids come in" do
      foreign = create(:image_style, organization: create(:organization), reference_images: [ png_upload("ajena.png") ])
      foreign_attachment = foreign.reference_images.attachments.sole
      style = save(reference_images: [ png_upload("a.png") ]).style

      expect(save(style.reload, remove_reference_image_ids: [ foreign_attachment.id ])).to be_success

      expect(ActiveStorage::Attachment.where(id: foreign_attachment.id)).to exist
      expect(foreign.reload.reference_images.map { |image| image.filename.to_s }).to eq([ "ajena.png" ])
      expect(style.reload.reference_images.count).to eq(1)
    end

    it "keeps the images untouched when nothing is uploaded or removed" do
      style = save(reference_images: [ png_upload("a.png") ]).style

      expect(save(style.reload, name: "Otro")).to be_success
      expect(style.reload.reference_images.count).to eq(1)
    end

    it "refuses a fifth image without losing the stored ones" do
      style = save(reference_images: Array.new(4) { |index| png_upload("#{index}.png") }).style

      result = save(style.reload, reference_images: [ png_upload("extra.png") ])

      expect(result).not_to be_success
      expect(result.style.errors.full_messages).to include("Las imágenes de referencia admiten como máximo 4 imágenes")
      expect(ImageStyle.find(style.id).reference_images.count).to eq(4)
    end
  end
end

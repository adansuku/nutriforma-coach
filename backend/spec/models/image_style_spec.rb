# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImageStyle do
  let(:organization) { create(:organization) }

  it "is valid with the factory defaults (fal + flux-lora, 16:9, inactive)" do
    style = build(:image_style)

    expect(style).to be_valid
    expect(described_class.new).to have_attributes(provider: "fal", aspect_ratio: "16:9", active: false)
  end

  describe "validations" do
    it "requires a name of at most 80 characters" do
      expect(build(:image_style, name: "")).not_to be_valid
      expect(build(:image_style, name: "a" * 81)).not_to be_valid
      expect(build(:image_style, name: "a" * 80)).to be_valid
    end

    it "accepts only the known item kinds, providers and aspect ratios" do
      expect(build(:image_style, item_kind: "food")).not_to be_valid
      expect(build(:image_style, provider: "midjourney")).not_to be_valid
      expect(build(:image_style, aspect_ratio: "2:1")).not_to be_valid
      described_class::ASPECT_RATIOS.each { |ratio| expect(build(:image_style, aspect_ratio: ratio)).to be_valid }
    end

    it "requires a model of the chosen provider, with an i18n message" do
      style = build(:image_style, provider: "openai", model: "fal-ai/flux-lora")

      expect(style).not_to be_valid
      expect(style.errors.full_messages).to include("El modelo no está disponible para este proveedor")
      expect(build(:image_style, provider: "openai", model: "gpt-image-1")).to be_valid
      expect(build(:image_style, provider: "fake", model: "fake-v1")).to be_valid
    end

    it "requires a base prompt of at most 2000 characters and a negative prompt of at most 1000" do
      expect(build(:image_style, base_prompt: " ")).not_to be_valid
      expect(build(:image_style, base_prompt: "a" * 2001)).not_to be_valid
      expect(build(:image_style, negative_prompt: "a" * 1001)).not_to be_valid
      expect(build(:image_style, negative_prompt: nil)).to be_valid
    end

    it "counts a prompt's line breaks once, though browsers submit them as CRLF" do
      style = build(:image_style, base_prompt: "a\r\n" * 1000, negative_prompt: "b\r\n" * 500)

      expect(style).to be_valid
      expect(style.base_prompt).to eq("a\n" * 1000)
      expect(style.negative_prompt).to eq("b\n" * 500)
    end

    it "accepts only https style URLs of at most 500 characters" do
      expect(build(:image_style, style_url: "https://cdn.example.com/lora.safetensors")).to be_valid
      expect(build(:image_style, style_url: "https://cdn.example.com/#{"a" * 480}")).not_to be_valid

      [ "http://cdn.example.com/lora", "ftp://x/y", "not a url", "https://" ].each do |url|
        style = build(:image_style, style_url: url)
        expect(style).not_to be_valid
        expect(style.errors.full_messages).to include("La URL de estilo debe ser una URL https válida")
      end
    end

    it "accepts a nil seed or an integer between 0 and 2147483647" do
      expect(build(:image_style, seed: nil)).to be_valid
      expect(build(:image_style, seed: 0)).to be_valid
      expect(build(:image_style, seed: 2_147_483_647)).to be_valid
      expect(build(:image_style, seed: -1)).not_to be_valid
      expect(build(:image_style, seed: 2_147_483_648)).not_to be_valid
      expect(build(:image_style, seed: 1.5)).not_to be_valid
    end

    it "allows only one active style per organization and kind" do
      create(:image_style, :active, organization: organization)

      duplicate = build(:image_style, :active, organization: organization)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors.full_messages).to include("Activo ya lo tiene otro estilo de este tipo")
      expect(build(:image_style, :active, :exercise, organization: organization)).to be_valid
      expect(build(:image_style, :active)).to be_valid
      expect(build(:image_style, organization: organization)).to be_valid
    end

    it "allows only one active global style per kind, also at the database level" do
      create(:image_style, :global, :active)

      expect(build(:image_style, :global, :active)).not_to be_valid
      expect { build(:image_style, :global, :active).save(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
      expect { build(:image_style, :active, organization: organization).save(validate: false) }.not_to raise_error
      expect { build(:image_style, :active, organization: organization).save(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "reference images" do
    it "accepts up to 4 PNG/JPEG/WebP images" do
      style = build(:image_style, reference_images: Array.new(4) { |index| png_upload("ref#{index}.png") })

      expect(style).to be_valid
      style.save!
      expect(style.reload.reference_images.count).to eq(4)
    end

    it "refuses more than 4 images" do
      style = build(:image_style, reference_images: Array.new(5) { |index| png_upload("ref#{index}.png") })

      expect(style).not_to be_valid
      expect(style.errors.full_messages).to include("Las imágenes de referencia admiten como máximo 4 imágenes")
    end

    it "refuses files that are not images" do
      style = build(:image_style, reference_images: [ text_upload ])

      expect(style).not_to be_valid
      expect(style.errors.full_messages).to include("Las imágenes de referencia deben ser PNG, JPEG o WebP")
    end

    it "refuses images larger than 5 MB" do
      big = png_upload("big.png", bytes: png_bytes + ("\x00".b * 5.megabytes))
      style = build(:image_style, reference_images: [ big ])

      expect(style).not_to be_valid
      expect(style.errors.full_messages).to include("Las imágenes de referencia no pueden pesar más de 5 MB cada una")
    end
  end

  describe ".effective_for" do
    it "prefers the organization's active style, then the active global one, else nil" do
      expect(described_class.effective_for(organization, "recipe")).to be_nil

      global = create(:image_style, :global, :active)
      create(:image_style, organization: organization)
      expect(described_class.effective_for(organization, "recipe")).to eq(global)
      expect(described_class.effective_for(nil, :recipe)).to eq(global)

      own = create(:image_style, :active, organization: organization)
      create(:image_style, :active)
      expect(described_class.effective_for(organization, :recipe)).to eq(own)
      expect(described_class.effective_for(organization, "exercise")).to be_nil
    end

    it "never picks another organization's active style, for an organization or for the global scope" do
      foreign = create(:image_style, :active, organization: create(:organization))

      expect(described_class.effective_for(organization, "recipe")).to be_nil
      expect(described_class.effective_for(nil, "recipe")).to be_nil

      global = create(:image_style, :global, :active)
      expect(described_class.effective_for(organization, "recipe")).to eq(global)
      expect(described_class.effective_for(foreign.organization, "recipe")).to eq(foreign)
    end
  end

  describe "scopes" do
    it "splits global and organization styles and orders recent first" do
      old = create(:image_style, organization: organization, created_at: 2.days.ago)
      new = create(:image_style, organization: organization)
      global = create(:image_style, :global)

      expect(described_class.global).to eq([ global ])
      expect(described_class.for_organization(organization).recent).to eq([ new, old ])
    end
  end

  it "destroys its generations (and their images) with it" do
    style = create(:image_style)
    generation = create(:image_generation, image_style: style)
    generation.image.attach(io: StringIO.new(png_bytes), filename: "p.png", content_type: "image/png")

    expect { style.destroy! }.to change(ImageGeneration, :count).by(-1)
      .and change(ActiveStorage::Attachment, :count).by(-1)
  end
end

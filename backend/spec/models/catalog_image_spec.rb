# frozen_string_literal: true

require "rails_helper"

RSpec.describe CatalogImage do
  shared_examples "a catalog image record" do |factory|
    subject(:record) { build(factory) }

    it "accepts a photo with a known origin" do
      record.image_url = "https://images.unsplash.com/photo-1?w=1600"
      record.image_origin = "stock"

      expect(record).to be_valid
    end

    it "requires an origin when there is a URL" do
      record.image_url = "https://example.test/a.jpg"
      record.image_origin = nil

      expect(record).not_to be_valid
      expect(record.errors[:image_origin]).to be_present
    end

    it "rejects an unknown origin" do
      record.image_url = "https://example.test/a.jpg"
      record.image_origin = "pinterest"

      expect(record).not_to be_valid
      expect(record.errors[:image_origin]).to be_present
    end

    it "accepts a plain http URL only when flagged as the app's own stored image (NUTRI-058)" do
      record = build(factory, image_url: "http://localhost:5002/rails/active_storage/blobs/redirect/x/a.png",
                              image_origin: "ai")
      expect(record).not_to be_valid

      record.trusted_image_url = true
      expect(record).to be_valid
    end

    it "rejects non-https URLs" do
      record.image_url = "http://example.test/a.jpg"
      record.image_origin = "own"

      expect(record).not_to be_valid
      expect(record.errors[:image_url]).to include("debe ser una URL https válida")
    end

    it "rejects URLs with whitespace" do
      record.image_url = "https://example.test/a b.jpg"
      record.image_origin = "own"

      expect(record).not_to be_valid
    end

    it "rejects URLs longer than 500 characters" do
      record.image_url = "https://example.test/#{'a' * 500}"
      record.image_origin = "own"

      expect(record).not_to be_valid
    end

    it "allows no image and reports the placeholder source" do
      record.image_url = nil
      record.image_origin = nil

      expect(record).to be_valid
      expect(record.image_source).to eq("placeholder")
    end

    it "treats a blank origin as no origin" do
      record.image_url = nil
      record.image_origin = ""

      expect(record).to be_valid
      expect(record.image_origin).to be_nil
    end

    it "rejects the display-only placeholder origin" do
      record.image_url = "https://example.test/a.jpg"
      record.image_origin = "placeholder"

      expect(record).not_to be_valid
      expect(record.errors[:image_origin]).to be_present
    end

    it "clears the origin and credit when the photo is removed" do
      record.image_url = "https://example.test/a.jpg"
      record.image_origin = "own"
      record.image_credit = "Nutriforma"

      record.image_url = nil
      record.valid?

      expect(record.image_origin).to be_nil
      expect(record.image_credit).to be_nil
    end

    it "strips whitespace around a valid URL" do
      record.image_url = "  https://example.test/a.jpg  "
      record.image_origin = "own"

      expect(record).to be_valid
      expect(record.image_url).to eq("https://example.test/a.jpg")
    end

    it "reports the stored origin when there is a photo" do
      record.image_url = "https://example.test/a.jpg"
      record.image_origin = "own"

      expect(record.image_source).to eq("own")
    end
  end

  it_behaves_like "a catalog image record", :recipe
  it_behaves_like "a catalog image record", :exercise
end

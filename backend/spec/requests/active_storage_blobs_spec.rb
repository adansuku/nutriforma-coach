# frozen_string_literal: true

require "rails_helper"

# NUTRI-057: Active Storage is enabled in this api_only app; the backoffice
# shows stored images through the blob routes (url_for / rails_blob_path).
RSpec.describe "Active Storage blob routes", type: :request do
  it "serves an attached image through its blob path" do
    generation = create(:image_generation)
    bytes = png_bytes
    generation.image.attach(io: StringIO.new(bytes), filename: "preview.png", content_type: "image/png")

    get Rails.application.routes.url_helpers.rails_blob_path(generation.image, only_path: true)
    expect(response).to have_http_status(:redirect)

    get response.location
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/png")
    expect(response.body.b).to eq(bytes)
  end

  it "proxies an attached image too" do
    generation = create(:image_generation)
    generation.image.attach(io: StringIO.new(png_bytes), filename: "preview.png", content_type: "image/png")

    get Rails.application.routes.url_helpers.rails_storage_proxy_path(generation.image, only_path: true)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/png")
  end
end

# frozen_string_literal: true

# Uploads for image style specs (NUTRI-057): a real small PNG built with
# Images::Png, or arbitrary bytes, as a form upload would arrive.
module ImageHelpers
  def png_bytes(width: 4, height: 3)
    Images::Png.gradient(width, height, top: [ 10, 20, 30 ], bottom: [ 200, 210, 220 ])
  end

  def png_upload(filename = "reference.png", bytes: png_bytes)
    Rack::Test::UploadedFile.new(StringIO.new(bytes), "image/png", true, original_filename: filename)
  end

  def text_upload(filename = "notes.txt")
    Rack::Test::UploadedFile.new(StringIO.new("plain text, not an image"), "text/plain", original_filename: filename)
  end
end

RSpec.configure do |config|
  config.include ImageHelpers
end

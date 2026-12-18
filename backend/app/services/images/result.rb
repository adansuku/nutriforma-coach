# frozen_string_literal: true

module Images
  # A generated image (NUTRI-057): its binary `bytes`, `content_type` and the
  # `seed` the provider used (nil when it ignores seeds).
  Result = Data.define(:bytes, :content_type, :seed) do
    def io
      StringIO.new(bytes)
    end

    def extension
      case content_type
      when "image/jpeg" then "jpg"
      when "image/webp" then "webp"
      else "png"
      end
    end
  end
end

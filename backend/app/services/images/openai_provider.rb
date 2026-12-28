# frozen_string_literal: true

require "base64"

module Images
  # OpenAI Images (NUTRI-057): `POST /v1/images/generations`, the PNG comes
  # back as base64. OpenAI has no negative prompt (it is appended as
  # "Avoid: …") and ignores the seed.
  class OpenaiProvider
    NAME = "openai"
    ENDPOINT = "https://api.openai.com/v1/images/generations"
    SIZES = {
      "16:9" => "1536x1024", "4:3" => "1536x1024", "1:1" => "1024x1024",
      "3:4" => "1024x1536", "9:16" => "1024x1536"
    }.freeze
    QUALITY = "medium"

    def initialize(api_key:, http: Http.new)
      @api_key = api_key
      @http = http
    end

    def name
      NAME
    end

    def generate(request)
      response = @http.post_json(ENDPOINT, body: body(request), headers: { "Authorization" => "Bearer #{@api_key}" })
      raise ProviderError, "openai status #{response.status}" unless response.success?

      Result.new(bytes: decode(response.body), content_type: "image/png", seed: nil)
    end

    private

    def body(request)
      { model: request.model, prompt: prompt(request), size: SIZES.fetch(request.aspect_ratio, SIZES["16:9"]),
        quality: QUALITY, n: 1 }
    end

    def prompt(request)
      return request.prompt if request.negative_prompt.blank?

      "#{request.prompt}\n\nAvoid: #{request.negative_prompt}"
    end

    def decode(body)
      encoded = JSON.parse(body).dig("data", 0, "b64_json") if body.present?
      raise ProviderError, "openai answer has no image" if encoded.blank?

      Base64.strict_decode64(encoded)
    rescue JSON::ParserError, ArgumentError, TypeError, NoMethodError
      raise ProviderError, "openai answer is not a valid image"
    end
  end
end

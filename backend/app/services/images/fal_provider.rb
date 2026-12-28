# frozen_string_literal: true

module Images
  # fal.ai (NUTRI-057): one synchronous call to `https://fal.run/<model>`,
  # then the image is downloaded from the https URL of the answer. Only
  # fal-ai/flux-lora gets the style's LoRA weights (`style_url`). Reference
  # images are not sent yet (PROVISIONAL).
  class FalProvider
    NAME = "fal"
    ENDPOINT = "https://fal.run/"
    LORA_MODELS = %w[fal-ai/flux-lora].freeze
    IMAGE_SIZES = {
      "16:9" => "landscape_16_9", "4:3" => "landscape_4_3", "1:1" => "square_hd",
      "3:4" => "portrait_4_3", "9:16" => "portrait_16_9"
    }.freeze

    def initialize(api_key:, http: Http.new)
      @api_key = api_key
      @http = http
    end

    def name
      NAME
    end

    def generate(request)
      response = @http.post_json("#{ENDPOINT}#{request.model}", body: body(request),
                                                                headers: { "Authorization" => "Key #{@api_key}" })
      raise ProviderError, "fal status #{response.status}" unless response.success?

      data = parse(response.body)
      image = download(data.dig("images", 0, "url"))
      Result.new(bytes: image.body, content_type: content_type(image, data), seed: data["seed"] || request.seed)
    end

    private

    def body(request)
      body = { prompt: request.prompt, image_size: IMAGE_SIZES.fetch(request.aspect_ratio, IMAGE_SIZES["16:9"]),
               num_images: 1 }
      body[:negative_prompt] = request.negative_prompt if request.negative_prompt.present?
      body[:seed] = request.seed unless request.seed.nil?
      body[:loras] = [ { path: request.style_url, scale: 1 } ] if lora?(request)
      body
    end

    def lora?(request)
      LORA_MODELS.include?(request.model) && request.style_url.present?
    end

    def parse(body)
      data = JSON.parse(body)
      raise ProviderError, "fal answer is not an object" unless data.is_a?(Hash)

      data
    rescue JSON::ParserError
      raise ProviderError, "fal answer is not JSON"
    end

    # Only https result URLs are fetched.
    def download(url)
      uri = URI.parse(url.to_s)
      raise ProviderError, "fal image url is not https" unless uri.is_a?(URI::HTTPS) && uri.host.present?

      image = @http.get(url)
      raise ProviderError, "fal image status #{image.status}" unless image.success?
      raise ProviderError, "fal image is empty" if image.body.blank?

      image
    rescue URI::InvalidURIError
      raise ProviderError, "fal image url is invalid"
    end

    def content_type(image, data)
      (image.content_type.presence || data.dig("images", 0, "content_type").presence || "image/jpeg")
        .split(";").first.strip
    end
  end
end

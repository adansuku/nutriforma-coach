# frozen_string_literal: true

require "net/http"

module Images
  # Minimal HTTP transport of the real image providers (NUTRI-057), over
  # Net::HTTP. Injectable, so provider specs pass a double and never touch
  # the network. Any transport failure (DNS, refused, TLS, timeout) becomes an
  # Images::ProviderError; HTTP statuses are returned as they are.
  class Http
    OPEN_TIMEOUT = 10
    READ_TIMEOUT = 120

    Response = Data.define(:status, :body, :content_type) do
      def success?
        status.between?(200, 299)
      end
    end

    def post_json(url, body:, headers: {})
      perform(url) do |uri|
        request = Net::HTTP::Post.new(uri)
        { "Content-Type" => "application/json", "Accept" => "application/json" }.merge(headers)
                                                                                .each { |name, value| request[name] = value }
        request.body = JSON.generate(body)
        request
      end
    end

    def get(url)
      perform(url) { |uri| Net::HTTP::Get.new(uri) }
    end

    private

    def perform(url)
      uri = URI(url)
      request = yield(uri)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                     open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.request(request)
      end
      Response.new(status: response.code.to_i, body: response.body.to_s, content_type: response["content-type"])
    rescue StandardError => e
      raise ProviderError, "#{e.class}: #{e.message}"
    end
  end
end

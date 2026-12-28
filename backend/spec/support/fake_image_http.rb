# frozen_string_literal: true

# HTTP double for the real image providers (NUTRI-057): records every call
# and answers with the queued responses, so no spec touches the network.
class FakeImageHttp
  Call = Data.define(:method, :url, :body, :headers)

  attr_reader :calls

  def initialize(*responses)
    @responses = responses
    @calls = []
  end

  def post_json(url, body:, headers: {})
    @calls << Call.new(method: :post, url: url, body: body, headers: headers)
    next_response
  end

  def get(url)
    @calls << Call.new(method: :get, url: url, body: nil, headers: {})
    next_response
  end

  def self.response(status, body = "", content_type: nil)
    body = JSON.generate(body) if body.is_a?(Hash)
    Images::Http::Response.new(status: status, body: body, content_type: content_type)
  end

  private

  def next_response
    response = @responses.shift
    raise response if response.is_a?(Exception)
    raise "FakeImageHttp: no response queued" unless response

    response
  end
end

# frozen_string_literal: true

# Helpers to authenticate request specs via JWT.
module AuthHelpers
  # Returns an Authorization header for the given user.
  def auth_header_for(user)
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { "Authorization" => "Bearer #{token}" }
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end

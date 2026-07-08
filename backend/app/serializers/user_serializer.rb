# frozen_string_literal: true

# Plain serializer matching the API contract shape for a user
# (docs/03-api → /users/me, /auth/*).
class UserSerializer
  def self.call(user)
    {
      id: user.id,
      email: user.email,
      name: user.name,
      subscription: user.subscription,
      created_at: user.created_at.iso8601
    }
  end
end

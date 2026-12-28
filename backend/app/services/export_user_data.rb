# frozen_string_literal: true

# GDPR data export (NUTRI-034): everything stored about the user, as a plain
# hash ready for JSON. Read-only; secrets are excluded by the serializer.
class ExportUserData
  def initialize(user)
    @user = user
  end

  def call
    UserExportSerializer.call(@user)
  end
end

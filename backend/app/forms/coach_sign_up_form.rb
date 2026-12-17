# frozen_string_literal: true

# Coach sign-up on the web (NUTRI-100): the account plus its organization.
# The organization name is required here, unlike in the API (provisional).
class CoachSignUpForm < AccountForm
  attribute :organization_name, :string

  validates :organization_name, presence: true
end

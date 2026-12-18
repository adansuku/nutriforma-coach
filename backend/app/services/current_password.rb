# frozen_string_literal: true

# Whether `password` is the user's current one (NUTRI-103). bcrypt raises
# ArgumentError on a null byte: that is simply a wrong password.
module CurrentPassword
  def self.matches?(user, password)
    password.exclude?("\0") && user.valid_password?(password)
  end
end

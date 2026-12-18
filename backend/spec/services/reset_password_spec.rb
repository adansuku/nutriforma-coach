# frozen_string_literal: true

require "rails_helper"

RSpec.describe ResetPassword do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, password: "oldpass123") }
  let!(:token) { user.send(:set_reset_password_token) }

  def reset(token: self.token, password: "newpass123")
    described_class.new(token: token, password: password).call
  end

  def error_types
    yield
    nil
  rescue ActiveRecord::RecordInvalid => e
    e.record.errors.map { |error| [ error.attribute, error.type ] }
  end

  it "changes the password, uses up the token and rotates the jti" do
    old_jti = user.jti

    expect(reset).to eq(user)

    user.reload
    expect(user.valid_password?("newpass123")).to be(true)
    expect(user.reset_password_token).to be_nil
    expect(user.jti).to be_present
    expect(user.jti).not_to eq(old_jti)
  end

  it "reports every token problem as the same error" do
    expired = travel(-User.reset_password_within - 1.minute) { create(:user).send(:set_reset_password_token) }
    reset(token: (used = create(:user).send(:set_reset_password_token)))

    [ nil, "", "wrong", expired, used ].each do |bad_token|
      expect(error_types { reset(token: bad_token) }).to eq([ [ :base, :invalid_reset_token ] ])
    end
  end

  it "does not accept an admin's token" do
    admin_token = create(:admin).send(:set_reset_password_token)

    expect(error_types { reset(token: admin_token) }).to eq([ [ :base, :invalid_reset_token ] ])
  end

  it "changes nothing for an invalid password, and the token still works" do
    { "abc" => :too_short, "" => :blank, nil => :blank, "new\u0000pass123" => :invalid }.each do |password, type|
      expect { expect(error_types { reset(password: password) }).to eq([ [ :password, type ] ]) }
        .not_to(change { user.reload.attributes })
    end

    expect { reset }.not_to raise_error
  end

  it "keeps the old password when the sessions cannot be revoked" do
    allow(User).to receive(:revoke_jwt).and_raise(ActiveRecord::StatementInvalid)

    expect { reset }.to raise_error(ActiveRecord::StatementInvalid)
    expect(user.reload.valid_password?("oldpass123")).to be(true)
  end
end

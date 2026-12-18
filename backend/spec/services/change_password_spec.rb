# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChangePassword do
  let(:user) { create(:user, :coach) }

  def change(current_password: "password123", password: "nueva-clave", password_confirmation: password)
    described_class.new(user, current_password: current_password, password: password,
                              password_confirmation: password_confirmation).call
  end

  def error_types(account)
    account.errors.map { |error| [ error.attribute, error.type ] }
  end

  it "changes the password and rotates the jti" do
    old_jti = user.jti

    expect(change.errors).to be_empty

    user.reload
    expect(user.valid_password?("nueva-clave")).to be(true)
    expect(user.valid_password?("password123")).to be(false)
    expect(user.jti).to be_present
    expect(user.jti).not_to eq(old_jti)
  end

  it "drops a pending recovery link" do
    user.send(:set_reset_password_token)

    change

    expect(user.reload.reset_password_token).to be_nil
  end

  it "changes nothing when the jti can't be rotated" do
    allow(User).to receive(:revoke_jwt).and_raise(ActiveRecord::StatementInvalid)

    expect { change }.to raise_error(ActiveRecord::StatementInvalid)
    expect(user.reload.valid_password?("password123")).to be(true)
  end

  {
    "a blank current password" => [ { current_password: "" }, [ :current_password, :blank ] ],
    "a missing current password" => [ { current_password: nil }, [ :current_password, :blank ] ],
    "a wrong current password" => [ { current_password: "wrong-one" }, [ :current_password, :invalid ] ],
    "the new password as the current one" => [ { current_password: "nueva-clave" }, [ :current_password, :invalid ] ],
    "a current password with a null byte" => [ { current_password: "password123\0" }, [ :current_password, :invalid ] ],
    "a blank password" => [ { password: "" }, [ :password, :blank ] ],
    "a missing password" => [ { password: nil }, [ :password, :blank ] ],
    "a short password" => [ { password: "12345" }, [ :password, :too_short ] ],
    "a long password" => [ { password: "a" * 129 }, [ :password, :too_long ] ],
    "a password with a null byte" => [ { password: "nueva\0clave" }, [ :password, :invalid ] ],
    "another confirmation" => [ { password_confirmation: "otra-clave" }, [ :password_confirmation, :confirmation ] ],
    "a missing confirmation" => [ { password_confirmation: nil }, [ :password_confirmation, :confirmation ] ]
  }.each do |description, (params, error)|
    it "refuses #{description}, changing nothing" do
      before = user.slice(:encrypted_password, :jti)

      expect(error_types(change(**params))).to eq([ error ])
      expect(user.reload.slice(:encrypted_password, :jti)).to eq(before)
    end
  end

  it "reports both passwords at once" do
    expect(error_types(change(current_password: "wrong-one", password: "123")))
      .to contain_exactly([ :current_password, :invalid ], [ :password, :too_short ])
  end
end

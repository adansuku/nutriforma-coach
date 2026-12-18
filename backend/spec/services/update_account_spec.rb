# frozen_string_literal: true

require "rails_helper"

RSpec.describe UpdateAccount do
  let(:user) { create(:user, :coach, name: "Laura Gil", email: "laura@club.test") }

  def update(name: "Laura Gil", email: "laura@club.test", current_password: "")
    described_class.new(user, name: name, email: email, current_password: current_password).call
  end

  def error_types(account)
    account.errors.map { |error| [ error.attribute, error.type ] }
  end

  it "saves a trimmed name without the password" do
    account = update(name: "  Laura Gil Pérez ")

    expect(account.errors).to be_empty
    expect(user.reload.name).to eq("Laura Gil Pérez")
  end

  it "changes the email, normalized, with the current password" do
    expect(update(email: " Nueva@Club.TEST ", current_password: "password123").errors).to be_empty
    expect(user.reload.email).to eq("nueva@club.test")
  end

  it "does not take a different case or spaces as a change of email" do
    expect(update(name: "Laura", email: " LAURA@club.test ").errors).to be_empty
    expect(user.reload).to have_attributes(name: "Laura", email: "laura@club.test")
  end

  it "does not ask for the password again for a wrong one when the email stays" do
    expect(update(name: "Laura", current_password: "nope").errors).to be_empty
  end

  it "drops a pending recovery link when the email changes" do
    user.send(:set_reset_password_token)

    update(email: "nueva@club.test", current_password: "password123")

    expect(user.reload.reset_password_token).to be_nil
  end

  {
    "a blank password" => [ "", :blank ],
    "a wrong password" => [ "wrong-password", :invalid ],
    "a password with a null byte" => [ "password123\0", :invalid ]
  }.each do |description, (password, type)|
    it "refuses a new email with #{description}, saving nothing" do
      account = update(name: "Otra", email: "nueva@club.test", current_password: password)

      expect(error_types(account)).to eq([ [ :current_password, type ] ])
      expect(account).to have_attributes(name: "Otra", email: "nueva@club.test")
      expect(user.reload).to have_attributes(name: "Laura Gil", email: "laura@club.test")
    end
  end

  it "requires the name and the email" do
    expect(error_types(update(name: "  "))).to eq([ [ :name, :blank ] ])
    expect(error_types(update(name: nil))).to eq([ [ :name, :blank ] ])
    expect(error_types(update(email: "", current_password: "password123"))).to eq([ [ :email, :blank ] ])
  end

  it "refuses a malformed, endless or taken email" do
    create(:user, email: "ocupado@club.test")

    { "laura" => :invalid, "#{'a' * 250}@club.test" => :invalid, "Ocupado@club.test" => :taken }.each do |email, type|
      expect(error_types(update(email: email, current_password: "password123"))).to eq([ [ :email, type ] ])
    end
  end

  it "reports an email taken meanwhile as taken" do
    other = create(:user, email: "ocupado@club.test")
    allow(User).to receive(:find).with(user.id).and_return(user)
    allow(user).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)

    expect(error_types(update(email: "x#{other.email}", current_password: "password123"))).to eq([ [ :email, :taken ] ])
  end

  it "takes null bytes as invalid" do
    expect(error_types(update(name: "Lau\0ra"))).to eq([ [ :name, :invalid ] ])
    expect(error_types(update(email: "nue\0va@club.test", current_password: "password123"))).to eq([ [ :email, :invalid ] ])
  end

  it "never touches the user it receives" do
    update(name: "")
    update(name: "Otra")

    expect(user.name).to eq("Laura Gil")
    expect(user.errors).to be_empty
  end
end

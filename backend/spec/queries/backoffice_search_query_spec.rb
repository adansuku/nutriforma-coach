# frozen_string_literal: true

require "rails_helper"

RSpec.describe BackofficeSearchQuery do
  subject(:query) { described_class.new }

  it "finds a published recipe by partial name, case-insensitively" do
    recipe = create(:recipe, name: "Lentejas estofadas")
    create(:recipe, :draft, name: "Lentejas con chorizo")

    result = query.call("lentejas")

    expect(result[:recipes]).to contain_exactly(recipe)
  end

  it "finds a published exercise by partial name" do
    exercise = create(:exercise, name: "Sentadilla búlgara")
    create(:exercise, status: "draft", name: "Sentadilla goblet")

    result = query.call("sentadilla")

    expect(result[:exercises]).to contain_exactly(exercise)
  end

  it "finds a food by partial name regardless of status" do
    food = create(:food, name: "Lenteja seca")

    result = query.call("lenteja")

    expect(result[:foods]).to contain_exactly(food)
  end

  it "matches accented catalog names with an unaccented term (seed uses tildes)" do
    food = create(:food, name: "Salmón")

    result = query.call("salmon")

    expect(result[:foods]).to contain_exactly(food)
  end

  it "finds a user by name or email, ignoring accents in the name" do
    by_name = create(:user, name: "Ana García", email: "a@test.com")
    by_email = create(:user, name: "Otro", email: "garcia@test.com")
    create(:user, name: "Sin relación", email: "x@test.com")

    result = query.call("garcia")

    expect(result[:users]).to contain_exactly(by_name, by_email)
  end

  # NUTRI-045 (regression): private library items are not staff content.
  it "never returns an organization's private items, even published" do
    organization = create(:organization)
    create(:recipe, name: "Lentejas privadas", organization: organization)
    create(:exercise, name: "Sentadilla privada", organization: organization)
    create(:food, name: "Lenteja privada", organization: organization)

    result = query.call("priva")

    expect(result[:recipes]).to be_empty
    expect(result[:exercises]).to be_empty
    expect(result[:foods]).to be_empty
  end

  it "returns empty results for a blank term without querying" do
    create(:recipe, name: "Lentejas")

    result = query.call("")

    expect(result[:recipes]).to be_empty
    expect(result[:exercises]).to be_empty
    expect(result[:foods]).to be_empty
    expect(result[:users]).to be_empty
  end

  it "returns empty results when nothing matches" do
    create(:recipe, name: "Lentejas")

    result = query.call("inexistente")

    expect(result[:recipes]).to be_empty
  end
end

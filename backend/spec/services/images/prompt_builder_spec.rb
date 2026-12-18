# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::PromptBuilder do
  let(:style) { build(:image_style, base_prompt: "  Bright editorial food photography.  ", aspect_ratio: "16:9") }

  it "builds a recipe prompt: base prompt, name + up to 5 foods by grams, framing" do
    recipe = create(:recipe, name: "Bowl de avena")
    { "Avena" => 80, "Leche" => 200, "Plátano" => 120, "Nueces" => 15, "Miel" => 10, "Canela" => 2.5 }
      .each { |name, grams| create(:recipe_food, recipe: recipe, food: create(:food, name: name), quantity_g: grams) }

    prompt = described_class.call(style: style, sample: recipe)

    expect(prompt).to eq(<<~PROMPT.chomp)
      Bright editorial food photography.
      Subject: Bowl de avena, made with Leche (200 g), Plátano (120 g), Avena (80 g), Nueces (15 g), Miel (10 g).
      Framing: 16:9 landscape, subject centered, no text, no frames, no filters, natural light.
    PROMPT
  end

  it "uses the recipe name alone when it has no foods, and keeps decimal grams" do
    recipe = create(:recipe, name: "Agua")
    expect(described_class.call(style: style, sample: recipe)).to include("Subject: Agua.")

    create(:recipe_food, recipe: recipe, food: create(:food, name: "Sal"), quantity_g: 2.5)
    expect(described_class.call(style: style, sample: recipe)).to include("Subject: Agua, made with Sal (2.5 g).")
  end

  it "builds an exercise prompt with name, muscle group, equipment and sport, skipping blanks" do
    style = build(:image_style, :exercise, aspect_ratio: "9:16")
    exercise = create(:exercise, name: "Sentadilla", muscle_group: "legs", equipment: nil, sport: "strength")

    prompt = described_class.call(style: style, sample: exercise)

    expect(prompt).to include("Subject: Sentadilla; muscle group: legs; sport: strength.")
    expect(prompt).to end_with("Framing: 9:16 portrait, subject centered, no text, no frames, no filters, natural light.")
  end

  it "never includes anything but catalog text" do
    organization = create(:organization, name: "Centro Privado")
    recipe = create(:recipe, :private_item, organization: organization, created_by: create(:user, name: "Ana Secreta"))

    prompt = described_class.call(style: style, sample: recipe)

    expect(prompt).not_to include("Centro Privado")
    expect(prompt).not_to include("Ana Secreta")
  end
end

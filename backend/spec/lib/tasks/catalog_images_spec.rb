# frozen_string_literal: true

require "rails_helper"

RSpec.describe "catalog:seed images" do
  it "publishes every recipe and exercise with a stock photo and credit" do
    seed_catalog!

    expect(Recipe.published.where(image_url: [ nil, "" ])).to be_empty
    expect(Exercise.published.where(image_url: [ nil, "" ])).to be_empty
    expect(Recipe.published.distinct.pluck(:image_origin)).to eq([ "stock" ])
    expect(Exercise.published.distinct.pluck(:image_origin)).to eq([ "stock" ])
    expect(Recipe.published.distinct.pluck(:image_credit)).to eq([ "Unsplash" ])
    expect(Recipe.published.first.image_url).to start_with("https://images.unsplash.com/")
  end

  it "crops every photo to the documented 16:9 frame" do
    seed_catalog!

    urls = Recipe.published.pluck(:image_url) + Exercise.published.pluck(:image_url)
    expect(urls).to all(include("w=1600&h=900&fit=crop"))
  end

  it "maps exercises by type and equipment" do
    seed_catalog!

    expect(Exercise.find_by!(type: "cardio").image_url).to include("photo-1483721310020")
    expect(Exercise.find_by!(type: "strength", equipment: "gym").image_url).to include("photo-1534438327276")
    expect(Exercise.find_by!(type: "strength", equipment: "home").image_url).to include("photo-1571019613454")
    expect(Exercise.find_by!(type: "mobility").image_url).to include("photo-1552674605")
  end

  it "maps recipes by their tags" do
    seed_catalog!

    breakfast = Recipe.find_by!("tags @> ARRAY['fermented']::varchar[]")
    bowl = Recipe.find_by!("tags @> ARRAY['plant_diversity']::varchar[]")
    plate = Recipe.where.not(
      "tags && ARRAY['prebiotic','fermented','high_fiber','plant_diversity']::varchar[]"
    ).first

    expect(breakfast.image_url).to include("photo-1540189549336")
    expect(bowl.image_url).to include("photo-1512621776951")
    expect(plate.image_url).to include("photo-1546069901")
  end

  it "is idempotent" do
    seed_catalog!
    before = Recipe.published.order(:name).pluck(:name, :image_url, :image_origin)

    seed_catalog!

    expect(Recipe.published.order(:name).pluck(:name, :image_url, :image_origin)).to eq(before)
    expect(Exercise.count).to eq(Exercise.published.count)
  end

  it "never overwrites an own or AI image" do
    seed_catalog!
    own = Recipe.published.first
    own.update!(
      image_url: "https://cdn.nutriforma.test/lentejas.jpg",
      image_origin: "own",
      image_credit: "Nutriforma"
    )

    seed_catalog!

    expect(own.reload.image_url).to eq("https://cdn.nutriforma.test/lentejas.jpg")
    expect(own.image_origin).to eq("own")
    expect(own.image_credit).to eq("Nutriforma")
  end
end

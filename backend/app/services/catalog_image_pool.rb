# frozen_string_literal: true

# Provisional catalog photography (NUTRI-011). Unsplash licence, 16:9 crop,
# same small pool for every item until the brand template exists. Licence and
# item → photo map: docs/08-diseno/imagenes.md.
module CatalogImagePool
  BASE = "https://images.unsplash.com"
  CREDIT = "Unsplash"
  WIDTH = 1600
  HEIGHT = 900

  PHOTOS = {
    food_bowl: "photo-1512621776951-a57141f2eefd",
    food_plate: "photo-1546069901-ba9599a7e63c",
    food_breakfast: "photo-1540189549336-e6e99c3679fe",
    ex_cardio: "photo-1483721310020-03333e577078",
    ex_strength: "photo-1552674605-db6ffd4facb5",
    ex_home: "photo-1571019613454-1cb2f99b2d8b",
    ex_gym: "photo-1534438327276-14e5300c3a48"
  }.freeze

  def self.url(key)
    "#{BASE}/#{PHOTOS.fetch(key)}?w=#{WIDTH}&h=#{HEIGHT}&fit=crop"
  end

  # Breakfast and fermented snacks read better with the breakfast photo; bowls
  # and legumes with the bowl; the rest are main plates.
  def self.for_recipe(tags)
    tags = Array(tags)
    return :food_breakfast if (tags & %w[prebiotic fermented]).any?
    return :food_bowl if (tags & %w[high_fiber plant_diversity]).any?

    :food_plate
  end

  # Technique drills (boxing, padel, swimming… NUTRI-049) share the
  # "strength and mobility" photo until per-sport photography exists.
  def self.for_exercise(attrs)
    return :ex_cardio if attrs[:type] == "cardio"
    return :ex_strength if %w[mobility technique].include?(attrs[:type])

    attrs[:equipment] == "gym" ? :ex_gym : :ex_home
  end

  # Refreshes stock photos (including ones picked by hand in the admin) but
  # never overwrites our own or AI images. A record with no photo has no
  # origin, so it is refilled on the next seed.
  def self.assign(record, key)
    return if record.image_origin.present? && record.image_origin != "stock"

    record.image_url = url(key)
    record.image_origin = "stock"
    record.image_credit = CREDIT
  end
end

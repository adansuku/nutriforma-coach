# frozen_string_literal: true

module Images
  # The prompt of an image of a library item (NUTRI-057): the style's base
  # prompt, a «Subject:» line with catalog text only (never personal data)
  # and the framing line of docs/08-diseno/imagenes.md.
  #   - recipe: name + up to 5 foods, heaviest first, with their grams;
  #   - exercise: name, muscle group, equipment and sport.
  # The prompt goes to the provider, so it is plain English apart from the
  # coach's own text.
  class PromptBuilder
    MAX_FOODS = 5
    ORIENTATIONS = {
      "16:9" => "landscape", "4:3" => "landscape", "1:1" => "square", "3:4" => "portrait", "9:16" => "portrait"
    }.freeze

    def self.call(style:, sample:)
      new(style, sample).call
    end

    def initialize(style, sample)
      @style = style
      @sample = sample
    end

    def call
      [ @style.base_prompt.to_s.strip, "Subject: #{subject}.", framing ].compact_blank.join("\n")
    end

    private

    def subject
      @sample.is_a?(Recipe) ? recipe_subject : exercise_subject
    end

    def recipe_subject
      foods = @sample.recipe_foods.includes(:food).sort_by { |row| -row.quantity_g.to_f }.first(MAX_FOODS)
      parts = foods.filter_map do |row|
        next if row.food.nil?

        row.quantity_g ? "#{row.food.name} (#{format_grams(row.quantity_g)} g)" : row.food.name
      end
      parts.empty? ? @sample.name : "#{@sample.name}, made with #{parts.join(", ")}"
    end

    def exercise_subject
      details = { "muscle group" => @sample.muscle_group, "equipment" => @sample.equipment, "sport" => @sample.sport }
                .filter_map { |label, value| "#{label}: #{value}" if value.present? }
      [ @sample.name, *details ].join("; ")
    end

    def framing
      orientation = ORIENTATIONS.fetch(@style.aspect_ratio, "landscape")
      "Framing: #{@style.aspect_ratio} #{orientation}, subject centered, no text, no frames, no filters, " \
        "natural light."
    end

    def format_grams(grams)
      grams.to_f.round == grams.to_f ? grams.to_f.round : grams.to_f.round(1)
    end
  end
end

# frozen_string_literal: true

module Rules
  # PROVISIONAL — maps a free-text Injury#area to the Exercise#muscle_group
  # values it should exclude. There is no validated clinical taxonomy for this
  # yet (see docs/05-reglas/motor-reglas.md §5, checklist item 8: "tablas de
  # equivalencia... contenido experto puro, no hay paper que lo dé hecho").
  # Pending validation by the domain expert — do not treat as authoritative.
  #
  # Fail-open by design: an unmapped area excludes nothing rather than raising,
  # since Injury#area is free text and we can't enumerate every input a user
  # might type. Matching is case-insensitive and trims whitespace/accents.
  module InjuryZoneMap
    ZONES = {
      "rodilla" => %w[legs],
      "tobillo" => %w[legs],
      "cadera" => %w[legs core],
      "isquiotibial" => %w[legs],
      "hombro" => %w[shoulders arms],
      "muneca" => %w[arms],
      "codo" => %w[arms],
      "lumbar" => %w[back core],
      "espalda" => %w[back],
      "cuello" => %w[shoulders]
    }.freeze

    module_function

    # muscle_groups excluded by a single area (empty if unmapped).
    def for_area(area)
      ZONES[normalize(area)] || []
    end

    # Union of excluded muscle_groups across several areas, deduplicated.
    def for_areas(areas)
      Array(areas).flat_map { |area| for_area(area) }.uniq
    end

    def normalize(area)
      area.to_s.strip.downcase.unicode_normalize(:nfkd).gsub(/[^\x00-\x7F]/, "")
    end
  end
end

# frozen_string_literal: true

class GenerateTrainingPlan
  # Raised for a coached athlete whose profile sport the MVP 1 engine can't
  # plan (NUTRI-049, NUTRI-108). The message is user-facing (i18n) and names
  # the sport.
  class UnsupportedSport < StandardError
    attr_reader :sport

    def initialize(sport)
      @sport = sport
      super(I18n.t("training_plans.unsupported_sport", sport: Sport.name_for(sport)))
    end
  end
end

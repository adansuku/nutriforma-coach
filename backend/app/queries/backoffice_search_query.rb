# frozen_string_literal: true

# Global search for the backoffice header. Global catalog only (never an
# organization's private library item, NUTRI-045), published-only for
# recipes/exercises; users match by name or email regardless of state.
# See docs/08-diseno/diseno-y-ux.md and context/changes/active/NUTRI-020.
class BackofficeSearchQuery
  def call(term)
    term = term.to_s.strip
    return empty_result if term.blank?

    pattern = "%#{term}%"
    {
      recipes: Recipe.global.published.where("unaccent(name) ILIKE unaccent(?)", pattern).order(:name).limit(10),
      exercises: Exercise.global.published.where("unaccent(name) ILIKE unaccent(?)", pattern).order(:name).limit(10),
      foods: Food.global.where("unaccent(name) ILIKE unaccent(?)", pattern).order(:name).limit(10),
      users: User.where("unaccent(name) ILIKE unaccent(:p) OR email ILIKE :p", p: pattern).order(:name).limit(10)
    }
  end

  private

  def empty_result
    { recipes: Recipe.none, exercises: Exercise.none, foods: Food.none, users: User.none }
  end
end

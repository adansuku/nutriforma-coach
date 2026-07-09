class Avo::Resources::Recipe < Avo::BaseResource
  self.icon = "tabler/outline/soup"
  self.search = {
    query: -> { query.ransack(name_cont: params[:q], m: "or").result(distinct: false) }
  }

  def fields
    field :id, as: :id
    field :name, as: :text
    field :base_servings, as: :number
    field :instructions, as: :textarea, only_on: %i[show edit]
    field :kcal, as: :number
    field :protein, as: :number
    field :carbs, as: :number
    field :fat, as: :number
    field :fiber_g, as: :number
    field :tags, as: :tags
    field :image_url, as: :text
    field :status, as: :select, options: Catalogable::STATUSES.index_by(&:itself)
    field :ai_origin, as: :code, language: "json", only_on: %i[show edit]
    field :recipe_foods, as: :has_many
    field :foods, as: :has_many, through: :recipe_foods
  end
end

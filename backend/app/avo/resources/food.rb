class Avo::Resources::Food < Avo::BaseResource
  self.icon = "tabler/outline/apple"
  self.search = {
    query: -> { query.ransack(name_cont: params[:q], m: "or").result(distinct: false) }
  }

  def fields
    field :id, as: :id
    field :name, as: :text
    field :source, as: :select, options: Food::SOURCES.index_by(&:itself)
    field :source_ref, as: :text
    field :kcal_100g, as: :number
    field :protein_100g, as: :number
    field :carbs_100g, as: :number
    field :fat_100g, as: :number
    field :fiber_100g, as: :number
    field :allergens, as: :tags
    field :tags, as: :tags
    field :household_unit, as: :text
    field :status, as: :select, options: Catalogable::STATUSES.index_by(&:itself)
    field :ai_origin, as: :code, language: "json", only_on: %i[show edit]
  end
end

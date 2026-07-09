class Avo::Resources::NutritionPlan < Avo::BaseResource
  # self.icon = "tabler/outline/users"
  # self.avatar = {
  #   source: :avatar
  # }
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    # field :avatar, as: :avatar
    field :user, as: :belongs_to
    field :starts_on, as: :date
    field :week, as: :number
    field :target_kcal, as: :number
    field :protein, as: :number
    field :carbs, as: :number
    field :fat, as: :number
  end
end

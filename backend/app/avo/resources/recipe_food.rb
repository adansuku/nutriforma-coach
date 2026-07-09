class Avo::Resources::RecipeFood < Avo::BaseResource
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
    field :recipe, as: :belongs_to
    field :food, as: :belongs_to
    field :quantity_g, as: :number
    field :note, as: :text
  end
end

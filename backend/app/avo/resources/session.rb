class Avo::Resources::Session < Avo::BaseResource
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
    field :training_plan, as: :belongs_to
    field :day, as: :number
    field :type, as: :text
    field :duration_minutes, as: :number
  end
end

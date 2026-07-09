class Avo::Resources::Adjustment < Avo::BaseResource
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
    field :checkin, as: :belongs_to
    field :date, as: :date
    field :delta_kcal, as: :number
    field :delta_volume, as: :number
    field :notes, as: :textarea
    field :rule, as: :text
  end
end

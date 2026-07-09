class Avo::Resources::Checkin < Avo::BaseResource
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
    field :week, as: :number
    field :date, as: :date
    field :weight, as: :number
    field :energy, as: :number
    field :hunger, as: :number
    field :sleep, as: :number
    field :adherence, as: :number
    field :workouts_done, as: :number
    field :digest_bloating, as: :number
    field :digest_transit, as: :number
    field :rpe, as: :number
    field :performance, as: :number
    field :discomfort, as: :text
  end
end

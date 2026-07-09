class Avo::Resources::SessionExercise < Avo::BaseResource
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
    field :session, as: :belongs_to
    field :exercise, as: :belongs_to
    field :sets, as: :number
    field :reps, as: :text
    field :rpe, as: :number
    field :rest_seconds, as: :number
    field :position, as: :number
  end
end

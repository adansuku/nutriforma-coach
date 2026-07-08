class Avo::Resources::Profile < Avo::BaseResource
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
    field :age, as: :number
    field :sex, as: :text
    field :weight, as: :number
    field :height, as: :number
    field :body_fat_pct, as: :number
    field :goal, as: :text
    field :sport, as: :text
    field :level, as: :text
    field :days_per_week, as: :number
    field :session_minutes, as: :number
    field :equipment, as: :text
    field :diet_prefs, as: :text
    field :allergies, as: :text
  end
end

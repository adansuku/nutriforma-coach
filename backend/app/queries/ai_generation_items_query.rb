# frozen_string_literal: true

# The drafts that still exist for a list of AI generations (NUTRI-055), in
# the order the AI produced them: { generation_id => [Exercise|Recipe] }.
# One query per kind, so a page of generation cards doesn't load them one by
# one.
class AiGenerationItemsQuery
  def initialize(generations)
    @generations = Array(generations)
  end

  def call
    @generations.group_by(&:item_model).each_with_object({}) do |(model, generations), map|
      records = model.where(id: generations.flat_map(&:item_ids)).index_by(&:id)
      generations.each { |generation| map[generation.id] = generation.item_ids.filter_map { |id| records[id] } }
    end
  end
end

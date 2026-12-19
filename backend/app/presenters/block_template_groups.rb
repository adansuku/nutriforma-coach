# frozen_string_literal: true

# Orders the templates of Nutriforma for the coach panel (NUTRI-114):
#   by_sport → [[sport key, blocks]] in the order of the sports, training
#              without a sport after them (nil) and the diet last (:nutrition);
#              within a group by kind (a session before its weeks), then in the
#              given order (the query's, by name)
#   by_kind  → { kind => blocks }, each kind in the order of the sports
class BlockTemplateGroups
  NUTRITION = :nutrition

  def initialize(blocks)
    @blocks = blocks
  end

  def by_sport
    @by_sport ||= sorted.group_by { |block| group_of(block) }.to_a
  end

  def by_kind
    @by_kind ||= sorted.group_by(&:kind)
  end

  private

  def sorted
    @sorted ||= @blocks.each_with_index.sort_by do |block, index|
      [ sport_position(group_of(block)), Block::KINDS.index(block.kind), index ]
    end.map(&:first)
  end

  def group_of(block)
    block.nutrition? ? NUTRITION : block.sport
  end

  def sport_position(group)
    return positions.size + 2 if group == NUTRITION

    positions.fetch(group, positions.size + (group.nil? ? 1 : 0))
  end

  def positions
    @positions ||= Sport.ordered.pluck(:key).each_with_index.to_h
  end
end

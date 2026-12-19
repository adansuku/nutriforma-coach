# frozen_string_literal: true

# NUTRI-114: builders for the global block templates (blocks without
# organization) used by the block, calendar and request specs.
module GlobalTemplateHelpers
  def global_session(exercises: 2, **attributes)
    create(:block, :global, **attributes).tap do |block|
      Array.new(exercises) { |index| create(:block_exercise, block: block, position: index, sets: 3 + index) }
    end
  end

  # days: { day_offset => child template }
  def global_composite(kind, days, **attributes)
    create(:block, :global, kind: kind, **attributes).tap do |parent|
      days.each { |offset, child| create(:block_slot, parent_block: parent, child_block: child, day_offset: offset) }
    end
  end
end

RSpec.configure do |config|
  config.include GlobalTemplateHelpers
end

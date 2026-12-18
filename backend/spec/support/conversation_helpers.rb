# frozen_string_literal: true

# A coached link with its roles, to spec NUTRI-060 (messages) end to end.
module ConversationHelpers
  def say(conversation, sender, body = "hello", **attributes)
    Messages::Send.new(conversation: conversation, sender: sender, body: body, **attributes).call
  end
end

RSpec.configure { |config| config.include ConversationHelpers }

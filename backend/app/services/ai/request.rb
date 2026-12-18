# frozen_string_literal: true

module Ai
  # What an AI client is asked (NUTRI-055). `task` is :exercises or :recipes;
  # `schema` the JSON schema of the structured output; `context` the plain
  # data the prompt was built from (brief + candidate foods / metrics), which
  # the real client ignores and FakeClient uses to build a valid answer.
  Request = Data.define(:task, :system, :prompt, :schema, :model, :context) do
    def initialize(task:, system:, prompt:, schema:, model:, context: {})
      super
    end
  end
end

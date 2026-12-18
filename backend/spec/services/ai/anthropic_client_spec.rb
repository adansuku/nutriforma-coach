# frozen_string_literal: true

require "rails_helper"

# The real client, against a stubbed SDK (no network, NUTRI-055).
RSpec.describe Ai::AnthropicClient do
  let(:messages) { double("messages") }
  let(:sdk) { double("Anthropic::Client", messages: messages) }
  let(:client) { described_class.new(sdk: sdk, max_tokens: 16_000) }
  let(:schema) { Ai::Prompts.items_schema(name: { type: "string" }) }
  let(:request) do
    Ai::Request.new(task: :recipes, system: "sys", prompt: "go", schema: schema, model: "claude-haiku-5-5")
  end

  def block(type, text = nil)
    Struct.new(:type, :text).new(type, text)
  end

  def message(content:, stop_reason: :end_turn, input: 900, output: 300)
    Struct.new(:content, :stop_reason, :usage, :model)
          .new(content, stop_reason, Struct.new(:input_tokens, :output_tokens).new(input, output), :"claude-haiku-5-5")
  end

  it "sends one structured-output request and parses the first text block" do
    expect(messages).to receive(:create).with(
      model: "claude-haiku-5-5", max_tokens: 16_000, system_: "sys",
      messages: [ { role: "user", content: "go" } ],
      output_config: { format: { type: "json_schema", schema: schema } }
    ).and_return(message(content: [ block(:thinking), block(:text, '{"items":[{"name":"A"}]}') ]))

    response = client.generate(request)

    expect(response).to have_attributes(data: { "items" => [ { "name" => "A" } ] }, input_tokens: 900,
                                        output_tokens: 300, model: "claude-haiku-5-5")
  end

  it "raises RefusedError on a refusal, keeping the tokens spent" do
    allow(messages).to receive(:create).and_return(message(content: [], stop_reason: :refusal, input: 50, output: 5))

    expect { client.generate(request) }.to raise_error(Ai::RefusedError) { |error|
      expect([ error.code, error.input_tokens, error.output_tokens ]).to eq([ "refused", 50, 5 ])
    }
  end

  it "raises InvalidOutputError on invalid JSON, a non-object or a truncated answer" do
    allow(messages).to receive(:create).and_return(message(content: [ block(:text, "{oops") ]))
    expect { client.generate(request) }.to raise_error(Ai::InvalidOutputError) { |e| expect(e.code).to eq("invalid_output") }

    allow(messages).to receive(:create).and_return(message(content: [ block(:text, "[1]") ]))
    expect { client.generate(request) }.to raise_error(Ai::InvalidOutputError)

    allow(messages).to receive(:create).and_return(message(content: [], stop_reason: :max_tokens))
    expect { client.generate(request) }.to raise_error(Ai::InvalidOutputError)
  end

  it "wraps SDK API errors in ClientError" do
    allow(messages).to receive(:create)
      .and_raise(Anthropic::Errors::APIConnectionError.new(url: URI("https://api.anthropic.com"), message: "down"))

    expect { client.generate(request) }.to raise_error(Ai::ClientError) { |e| expect(e.code).to eq("client_error") }
  end
end

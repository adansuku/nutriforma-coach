# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("lib/logging/json_formatter")

RSpec.describe Logging::JsonFormatter do
  let(:io) { StringIO.new }
  let(:logger) do
    ActiveSupport::TaggedLogging.new(Logger.new(io)).tap { |l| l.formatter = described_class.new }
  end

  it "writes one JSON object per line with level and message" do
    logger.info("hello")
    line = JSON.parse(io.string)
    expect(line).to include("level" => "INFO", "message" => "hello")
    expect(Time.iso8601(line["time"])).to be_present
    expect(io.string.lines.size).to eq(1)
  end

  it "includes the tags of tagged logging" do
    logger.tagged("req-123") { logger.warn("slow") }
    expect(JSON.parse(io.string)).to include("tags" => [ "req-123" ], "level" => "WARN")
  end

  it "keeps a multi-line message on a single JSON line" do
    logger.error("a\nb")
    expect(io.string.lines.size).to eq(1)
    expect(JSON.parse(io.string)["message"]).to eq("a\nb")
  end

  it "replaces malformed and binary bytes instead of raising" do
    logger.info("bad \xFF byte")
    logger.info("ca\u00F1a \xFF".b)
    messages = io.string.lines.map { |line| JSON.parse(line)["message"] }
    expect(messages).to eq([ "bad \uFFFD byte", "ca\u00F1a \uFFFD" ])
  end

  it "logs exceptions with class and message" do
    logger.error(ArgumentError.new("boom"))
    expect(JSON.parse(io.string)["message"]).to eq("ArgumentError: boom")
  end
end

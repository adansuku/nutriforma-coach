# frozen_string_literal: true

require "json"
require "time"
require "active_support/tagged_logging"

module Logging
  # One JSON object per log line (enabled in production with RAILS_LOG_FORMAT=json).
  # Keeps ActiveSupport::TaggedLogging semantics: tags (the request id) go in `tags`.
  class JsonFormatter < ::Logger::Formatter
    include ActiveSupport::TaggedLogging::Formatter

    def call(severity, time, progname, message)
      payload = {
        time: time.utc.iso8601(3),
        level: severity,
        message: utf8(format_message(message)).strip
      }
      payload[:progname] = progname if progname
      tags = current_tags
      payload[:tags] = tags.map { |tag| utf8(tag) } if tags.any?
      "#{payload.to_json}\n"
    end

    private

    # Logging must never raise: binary or malformed bytes (user input, upstream
    # responses) are replaced instead of breaking JSON generation.
    def utf8(value)
      text = value.to_s
      text = text.dup.force_encoding(Encoding::UTF_8) if text.encoding == Encoding::BINARY
      text.encode(Encoding::UTF_8, invalid: :replace, undef: :replace).scrub
    end

    def format_message(message)
      case message
      when String then message
      when Exception then "#{message.class}: #{message.message}"
      else message.inspect
      end
    end
  end
end

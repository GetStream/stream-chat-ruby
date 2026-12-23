# typed: strict
# frozen_string_literal: true

require 'uri'
require 'stream-chat/types'

module StreamChat
  extend T::Sig

  sig { params(sort: T.nilable(T::Hash[String, Integer])).returns(SortArray) }
  def self.get_sort_fields(sort)
    sort_fields = T.let([], SortArray)
    sort&.each do |k, v|
      sort_fields << { field: k, direction: v }
    end
    sort_fields
  end

  # Normalizes a timestamp to RFC 3339 / ISO 8601 string format.
  sig { params(timestamp: T.any(DateTime, Time, String)).returns(String) }
  def self.normalize_timestamp(timestamp)
    case timestamp
    when DateTime then timestamp.rfc3339
    when Time then timestamp.iso8601
    else timestamp
    end
  end

  # Percent-encodes a value as one RFC 3986 path segment, so that an ID holding
  # characters such as "/", "?" or "#" never changes the endpoint of a request.
  # Dot segments can't be encoded (URL parsers resolve them), so they are rejected.
  sig { params(value: T.untyped).returns(String) }
  def self.path_segment(value)
    segment = value.to_s
    raise ArgumentError, "path segment must not be nil, empty, '.' or '..', got #{value.inspect}" if ['', '.', '..'].include?(segment)

    # Form encoding writes a space as "+", which is a literal plus sign in a path.
    URI.encode_www_form_component(segment).gsub('+', '%20')
  end
end

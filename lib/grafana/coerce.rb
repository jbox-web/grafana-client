# frozen_string_literal: true

require 'date'
require 'time'

module Grafana
  # Grafana expresses every timestamp in **milliseconds** since the epoch — a unit no Ruby time
  # type produces naturally, and an easy thing to get wrong by three orders of magnitude. This
  # absorbs that quirk: domains take Time, Date, String or epoch seconds and hand milliseconds
  # to the transport.
  #
  # Note the contrast with openobserve-client, which converts to **micro**seconds. Same idea,
  # different factor — which is precisely why neither gem lets callers do the arithmetic.
  module Coerce
    # Milliseconds in one second.
    PER_SECOND = 1000

    module_function

    # Convert a point in time to milliseconds since the epoch.
    #
    # A Numeric is read as epoch **seconds**, matching `Time#to_i` — never as milliseconds, so a
    # value that is already converted is never silently accepted twice.
    #
    # @param value [Time, DateTime, Date, String, Numeric, nil]
    # @return [Integer, nil] milliseconds, or nil when `value` is nil
    # @raise [Grafana::Client::Error] when the value is not a point in time
    def millis(value)
      case value
      when nil     then nil
      when Numeric then (value * PER_SECOND).round
      else (as_time(value).to_r * PER_SECOND).round
      end
    end

    # @param value [Time, DateTime, Date, String]
    # @return [Time]
    # @raise [Grafana::Client::Error] when the value is not a point in time
    def as_time(value)
      case value
      when Time     then value
      when DateTime then value.to_time
      when Date     then Time.new(value.year, value.month, value.day)
      when String   then Time.parse(value)
      else
        raise Client::Error, "cannot read #{value.class} as a point in time"
      end
    rescue ArgumentError => e
      raise Client::Error, "cannot read #{value.inspect} as a point in time: #{e.message}"
    end

    # Build the `[from, to]` millisecond pair time-bounded endpoints take.
    #
    # @param from [Time, Date, String, Numeric, nil] lower bound
    # @param to [Time, Date, String, Numeric, nil] upper bound; defaults to `now`
    # @param last [Numeric, nil] trailing window length in seconds, e.g. `3600`
    # @param now [Time] reference for `last` and for the default upper bound; injectable so
    #   specs need no clock stubbing
    # @return [Array(Integer, Integer)]
    # @raise [Grafana::Client::Error] when no lower bound is given, or the window is inverted
    #   (which the server would answer with an empty, and very puzzling, result)
    def window(from: nil, to: nil, last: nil, now: Time.now)
      end_time   = millis(to) || millis(now)
      start_time = millis(from) || (last && (end_time - (last * PER_SECOND).round))

      raise Client::Error, 'a time range needs a lower bound: pass from: or last:' if start_time.nil?
      raise Client::Error, 'the window start must be before its end' if start_time >= end_time

      [start_time, end_time]
    end
  end
end

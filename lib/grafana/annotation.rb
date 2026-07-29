# frozen_string_literal: true

module Grafana
  # An annotation — an event overlaid on a panel's time axis.
  #
  # Timestamps come back in milliseconds; {#at} and {#ends_at} hand back Time objects so callers
  # never divide by 1000 themselves.
  class Annotation < Record
    # @return [String, nil] the annotation body
    def text
      self['text']
    end

    # @return [Array<String>] its tags
    def tags
      Array(self['tags'])
    end

    # @return [Time, nil] when it happened
    def at
      to_time(self['time'])
    end

    # @return [Time, nil] when it ended, for a region annotation
    def ends_at
      to_time(self['timeEnd'])
    end

    private

    def to_time(millis)
      return nil if millis.nil? || millis.to_i.zero?

      Time.at(millis / Coerce::PER_SECOND.to_f)
    end
  end
end

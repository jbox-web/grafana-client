# frozen_string_literal: true

module Grafana
  # A mute timing — the recurring windows during which notifications are suppressed.
  #
  # Addressed by name: mute timings carry no uid.
  class MuteTiming < Record
    # @return [String, nil] its name
    def name
      self['name']
    end

    # @return [Array] the time intervals it suppresses over
    def intervals
      Array(self['time_intervals'] || self['timeIntervals'])
    end
  end
end

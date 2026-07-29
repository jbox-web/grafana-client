# frozen_string_literal: true

module Grafana
  # A contact point — where a firing alert gets delivered.
  class ContactPoint < Record
    # @return [String, nil] its name, which the notification policy tree routes to
    def name
      self['name']
    end

    # @return [String, nil] the integration type, e.g. "email", "slack", "webhook"
    def type
      self['type']
    end
  end
end

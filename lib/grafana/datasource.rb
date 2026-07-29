# frozen_string_literal: true

module Grafana
  # A datasource. Plugin-specific settings stay under `jsonData` in {#raw}.
  class Datasource < Record
    # @return [String, nil] the datasource name, as shown in the UI
    def name
      self['name']
    end

    # @return [String, nil] the plugin type, e.g. "prometheus", "loki"
    def type
      self['type']
    end

    # @return [Boolean] whether it is the organization's default datasource
    def default?
      !!self['isDefault']
    end
  end
end

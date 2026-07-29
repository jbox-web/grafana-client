# frozen_string_literal: true

module Grafana
  # An alert rule, as served by the provisioning API.
  class AlertRule < Record
    # @return [String, nil] the rule title
    def title
      self['title']
    end

    # @return [String, nil] the uid of the folder it belongs to
    def folder_uid
      self['folderUID'] || self['folder_uid']
    end

    # @return [Boolean] whether the rule is currently paused
    def paused?
      !!self['isPaused']
    end

    # A rule created through the provisioning API is marked as provisioned and becomes read-only
    # in the UI unless provenance was disabled on write.
    #
    # @return [Boolean]
    def provisioned?
      value = self['provenance']

      !(value.nil? || value.to_s.empty?)
    end
  end
end

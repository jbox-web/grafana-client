# frozen_string_literal: true

module Grafana
  # A dashboard. The panel layout stays untouched under {#raw}; a search hit carries only the
  # metadata, a full fetch carries the panels too.
  class Dashboard < Record
    # @return [String, nil] the dashboard title
    def title
      self['title']
    end

    # @return [String, nil] the uid of the folder it lives in
    def folder_uid
      self['folderUid']
    end

    # @return [Array] the panels, when the payload came from a full fetch rather than a search
    def panels
      Array(self['panels'])
    end

    # @return [Array<String>] its tags
    def tags
      Array(self['tags'])
    end
  end
end

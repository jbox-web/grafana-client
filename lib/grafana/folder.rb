# frozen_string_literal: true

module Grafana
  # A folder — the container dashboards and alert rules are filed under.
  class Folder < Record
    # @return [String, nil] the folder title
    def title
      self['title']
    end

    # @return [String, nil] the parent folder's uid, or nil at the root
    def parent_uid
      self['parentUid']
    end
  end
end

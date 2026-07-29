# frozen_string_literal: true

module Grafana
  # The notification policy tree that routes alerts to contact points. There is one per
  # organization, so this is always a single object — never a list.
  class NotificationPolicy < Record
    # @return [String, nil] the contact point this route delivers to
    def receiver
      self['receiver']
    end

    # @return [Array<Grafana::NotificationPolicy>] the child routes, evaluated before this one
    def routes
      Array(self['routes']).map { |route| self.class.from(route) }
    end
  end
end

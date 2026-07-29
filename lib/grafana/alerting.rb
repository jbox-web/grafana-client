# frozen_string_literal: true

module Grafana
  # Alerting, as far as Grafana's OpenAPI document goes: the **provisioning** surface
  # (`/api/v1/provisioning/*`) — alert rules, contact points, the notification policy tree,
  # mute timings and notification templates.
  #
  # What is NOT here, and why: silences and the alerts' runtime state (firing, pending) live
  # under `/api/alertmanager/…`, `/api/ruler/…` and `/api/prometheus/…`, which Grafana does not
  # document in its OpenAPI file. The transport gem is generated from that file, so those
  # endpoints exist in no layer of this stack. That is a limit of the source, not a choice.
  #
  # Every one of these resources is served by the same transport class (`Api::V1`) with a
  # `provisioning_`-prefixed method per operation. Splitting them into five sub-domains here is
  # what makes `alerting.rules.list` read like a resource instead of a prefix search.
  class Alerting
    # @param client [Grafana::Client]
    def initialize(client)
      @client        = client
      @rules         = nil
      @contact_points = nil
      @policies      = nil
      @mute_timings  = nil
      @templates     = nil
    end

    # @return [Grafana::Alerting::Rules] alert rules
    def rules
      @rules ||= Rules.new(@client)
    end

    # @return [Grafana::Alerting::ContactPoints] where firing alerts get delivered
    def contact_points
      @contact_points ||= ContactPoints.new(@client)
    end

    # @return [Grafana::Alerting::Policies] the routing tree
    def policies
      @policies ||= Policies.new(@client)
    end

    # @return [Grafana::Alerting::MuteTimings] recurring notification-suppression windows
    def mute_timings
      @mute_timings ||= MuteTimings.new(@client)
    end

    # @return [Grafana::Alerting::Templates] notification templates
    def templates
      @templates ||= Templates.new(@client)
    end
  end
end

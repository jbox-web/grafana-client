# frozen_string_literal: true

module Grafana
  class Alerting
    # Contact points — where a firing alert gets delivered (email, Slack, webhook, …).
    class ContactPoints < Provisioned
      # @param name [String, nil] restrict to contact points with this name
      # @return [Array<Grafana::ContactPoint>]
      def list(name: nil)
        payload = collection { v1.provisioning_contact_points(name: name).data }

        Array(payload).map { |point| ContactPoint.from(point) }
      end

      # @param editable [Boolean] leave it editable in the UI (disables provenance)
      # @param attributes [Hash] name:, type:, settings:, …
      # @return [Grafana::ContactPoint]
      def create(editable: false, **attributes)
        payload = call do
          v1.provisioning_contact_points_post(
            x_disable_provenance:   provenance_header(editable),
            embedded_contact_point: Grafana::Api::Models::EmbeddedContactPoint.new(**attributes)
          ).data
        end

        ContactPoint.from(payload)
      end

      # @param uid [String] contact point uid
      # @return [Grafana::ContactPoint]
      def update(uid, editable: false, **attributes)
        payload = call do
          v1.provisioning_contact_points_put(
            uid:                    uid,
            x_disable_provenance:   provenance_header(editable),
            embedded_contact_point: Grafana::Api::Models::EmbeddedContactPoint.new(**attributes)
          ).data
        end

        ContactPoint.from(payload)
      end

      # @param uid [String] contact point uid
      # @return [void]
      def delete(uid)
        call { v1.provisioning_contact_points_delete(uid: uid) }
        nil
      end
    end
  end
end

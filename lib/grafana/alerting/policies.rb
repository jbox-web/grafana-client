# frozen_string_literal: true

module Grafana
  class Alerting
    # The notification policy tree — the routing that decides which contact point a given alert
    # reaches.
    #
    # There is exactly **one** tree per organization, so this domain has no list and no create:
    # {#get} reads it, {#update} replaces it wholesale, {#reset} restores the default.
    class Policies < Provisioned
      # @return [Grafana::NotificationPolicy] the root of the routing tree
      def get
        NotificationPolicy.from(one('notification policy tree') { v1.provisioning_policies.data })
      end

      # Replace the whole tree. There is no partial update: send the complete route.
      #
      # @param editable [Boolean] leave the tree editable in the UI (disables provenance)
      # @param attributes [Hash] the route definition, as plain keys
      # @return [Grafana::NotificationPolicy]
      def update(editable: false, **attributes)
        payload = call do
          v1.provisioning_policies_put(
            x_disable_provenance: provenance_header(editable),
            route:                Grafana::Api::Models::Route.new(**attributes)
          ).data
        end

        NotificationPolicy.from(payload)
      end

      # Restore the default tree.
      #
      # @return [void]
      def reset
        call { v1.provisioning_policies_delete }
        nil
      end

      # @return [Object] the tree as a provisioning document
      def export(format: nil)
        collection { v1.provisioning_policies_export(format: format).data }
      end
    end
  end
end

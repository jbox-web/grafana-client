# frozen_string_literal: true

module Grafana
  class Alerting
    # Alert rules.
    class Rules < Provisioned
      # @return [Array<Grafana::AlertRule>]
      def list
        payload = collection { v1.provisioning_alert_rules.data }

        Array(payload).map { |rule| AlertRule.from(rule) }
      end

      # @param uid [String] rule uid
      # @return [Grafana::AlertRule]
      # @raise [Grafana::Client::NotFound]
      def get(uid)
        AlertRule.from(one('alert rule') { v1.provisioning_alert_rules_get(uid: uid).data })
      end

      # @param editable [Boolean] leave the rule editable in the UI (disables provenance)
      # @param attributes [Hash] the rule definition, as plain keys
      # @return [Grafana::AlertRule]
      def create(editable: false, **attributes)
        attributes = with_org(attributes)

        payload = call do
          v1.provisioning_alert_rules_post(
            x_disable_provenance:   provenance_header(editable),
            provisioned_alert_rule: Grafana::Api::Models::ProvisionedAlertRule.new(**attributes)
          ).data
        end

        AlertRule.from(payload)
      end

      # @param uid [String] rule uid
      # @param editable [Boolean] leave the rule editable in the UI
      # @param attributes [Hash] the full rule definition — this endpoint replaces, it does not patch
      # @return [Grafana::AlertRule]
      def update(uid, editable: false, **attributes)
        attributes = with_org(attributes)

        payload = call do
          v1.provisioning_alert_rules_put(
            uid:                    uid,
            x_disable_provenance:   provenance_header(editable),
            provisioned_alert_rule: Grafana::Api::Models::ProvisionedAlertRule.new(**attributes)
          ).data
        end

        AlertRule.from(payload)
      end

      # @param uid [String] rule uid
      # @return [void]
      def delete(uid)
        call { v1.provisioning_alert_rules_delete(uid: uid) }
        nil
      end

      # The model requires `org_id`, and Grafana offers no way to infer it server-side. Filling it
      # from the session is exactly the kind of bookkeeping this wrapper exists to remove — but
      # only when the caller did not state one, since a cross-org write is legitimate.
      #
      # @api private
      def with_org(attributes)
        return attributes if attributes.key?(:org_id)

        attributes.merge(org_id: client.organization_id)
      end

      # Export the rules as the YAML/JSON provisioning file Grafana can re-import.
      #
      # @param format [String, nil] "yaml" or "json"
      # @return [Object] the exported document, in the requested format
      def export(format: nil, folder_uid: nil, group: nil)
        collection { v1.provisioning_alert_rules_export(format: format, folder_uid: folder_uid, group: group).data }
      end
    end
  end
end

# frozen_string_literal: true

module Grafana
  class Alerting
    # Notification templates — the Go templates that shape a notification's title and body.
    #
    # Addressed by name, like mute timings.
    class Templates < Provisioned
      # @return [Array<Grafana::Record>]
      def list
        payload = collection { v1.provisioning_templates.data }

        Array(payload).map { |template| Record.from(template) }
      end

      # @param name [String] template name
      # @return [Grafana::Record]
      # @raise [Grafana::Client::NotFound]
      def get(name)
        Record.from(one('notification template') { v1.provisioning_templates_get(name: name).data })
      end

      # Create or replace a template — this endpoint is a PUT, so it does both.
      #
      # @param name [String] template name
      # @param template [String] the Go template body
      # @param editable [Boolean] leave it editable in the UI (disables provenance)
      # @return [Grafana::Record]
      def save(name, template:, editable: false)
        payload = call do
          v1.provisioning_templates_put(
            name:                          name,
            x_disable_provenance:          provenance_header(editable),
            notification_template_content: Grafana::Api::Models::NotificationTemplateContent.new(template: template)
          ).data
        end

        Record.from(payload)
      end

      # @param name [String] template name
      # @return [void]
      def delete(name)
        call { v1.provisioning_templates_delete(name: name) }
        nil
      end
    end
  end
end

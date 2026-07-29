# frozen_string_literal: true

module Grafana
  class Alerting
    # Shared base for the five provisioning sub-domains. They all talk to the same transport
    # class and all share one quirk worth absorbing: **provenance**.
    #
    # Anything created through the provisioning API is marked as provisioned, which makes it
    # read-only in the UI — a surprise the first time it happens. Sending the
    # `X-Disable-Provenance` header opts out, so every write here takes `editable:` and
    # translates it. The header is a string on the wire, not a boolean.
    class Provisioned < Resource
      # @api private
      def provenance_header(editable)
        editable ? 'true' : nil
      end

      # @return [Grafana::Api::V1] the transport class every provisioning operation lives on
      def v1
        sub(Grafana::Api::V1)
      end
    end
  end
end

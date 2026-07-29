# frozen_string_literal: true

module Grafana
  class Alerting
    # Mute timings — the recurring windows during which notifications are suppressed
    # (nights, weekends, maintenance slots).
    #
    # Unlike rules and contact points, a mute timing is addressed by its **name**, not a uid.
    class MuteTimings < Provisioned
      # @return [Array<Grafana::MuteTiming>]
      def list
        payload = collection { v1.provisioning_mute_timings.data }

        Array(payload).map { |timing| MuteTiming.from(timing) }
      end

      # @param name [String] mute timing name
      # @return [Grafana::MuteTiming]
      # @raise [Grafana::Client::NotFound]
      def get(name)
        MuteTiming.from(one('mute timing') { v1.provisioning_mute_timings_get(name: name).data })
      end

      # @param editable [Boolean] leave it editable in the UI (disables provenance)
      # @param attributes [Hash] name:, time_intervals:
      # @return [Grafana::MuteTiming]
      def create(editable: false, **attributes)
        payload = call do
          v1.provisioning_mute_timings_post(
            x_disable_provenance: provenance_header(editable),
            mute_time_interval:   Grafana::Api::Models::MuteTimeInterval.new(**attributes)
          ).data
        end

        MuteTiming.from(payload)
      end

      # @param name [String] mute timing name
      # @return [Grafana::MuteTiming]
      def update(name, editable: false, **attributes)
        payload = call do
          v1.provisioning_mute_timings_put(
            name:                 name,
            x_disable_provenance: provenance_header(editable),
            mute_time_interval:   Grafana::Api::Models::MuteTimeInterval.new(**attributes)
          ).data
        end

        MuteTiming.from(payload)
      end

      # @param name [String] mute timing name
      # @return [void]
      def delete(name)
        call { v1.provisioning_mute_timings_delete(name: name) }
        nil
      end
    end
  end
end

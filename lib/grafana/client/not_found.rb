# frozen_string_literal: true

module Grafana
  class Client
    # Raised when a single object (dashboard, folder, datasource, alert rule, …) is requested by
    # uid or name and Grafana answers 404. Distinct from an empty list, which is normalised to
    # `[]` and never raises.
    class NotFound < Error
    end
  end
end

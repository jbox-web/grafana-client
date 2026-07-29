# frozen_string_literal: true

module Grafana
  class Client
    # Raised on 401: Grafana rejected the credential itself.
    class Unauthorized < Error
    end
  end
end

# frozen_string_literal: true

module Grafana
  class Client
    # Raised on 403: the credential is valid but its role does not allow the operation.
    class Forbidden < Error
    end
  end
end

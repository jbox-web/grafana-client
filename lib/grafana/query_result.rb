# frozen_string_literal: true

module Grafana
  # The envelope a datasource query returns. Grafana does not answer with bare rows: results are
  # keyed by each query's `refId`, and each holds data frames. Returning the envelope rather
  # than just the frames keeps every query's result reachable when several were sent at once.
  class QueryResult < Record
    # @return [Hash] results keyed by refId
    def results
      raw['results'] || {}
    end

    # @return [Array<String>] the refIds that came back
    def ref_ids
      results.keys
    end

    # @param ref_id [String] the query label, e.g. "A"
    # @return [Array] that query's data frames, or [] when it returned none
    def frames_for(ref_id)
      Array(results.dig(ref_id.to_s, 'frames'))
    end

    # @param ref_id [String] the query label
    # @return [String, nil] the error Grafana reported for that query, if any
    def error_for(ref_id)
      results.dig(ref_id.to_s, 'error')
    end

    # @return [Boolean] whether any of the queries reported an error
    def errors?
      results.any? { |_ref, result| result.is_a?(Hash) && result['error'] }
    end
  end
end

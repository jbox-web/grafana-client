# frozen_string_literal: true

module Grafana
  # Datasource queries — the `/ds/query` endpoint the UI itself uses to fill a panel.
  #
  # The raw call is verbose out of proportion to the question asked: each query has to carry its
  # own `refId` and `datasource` block, and the window is expressed as strings. This domain
  # reduces that to "a datasource, some queries, a window".
  #
  # @example
  #   grafana.queries.run(datasource_uid: "prom", queries: [{ "expr" => "up" }], last: 3600)
  class Queries < Resource
    # Grafana labels each query in a request with a letter, and keys the results by that label.
    REF_IDS = ('A'..'Z').to_a.freeze

    # Run one or more queries against a datasource.
    #
    # `from`/`to` accept Grafana's own relative expressions (`"now-6h"`, `"now"`) untouched;
    # anything else is converted to epoch milliseconds. The endpoint wants strings either way.
    #
    # @param datasource_uid [String] the datasource every query runs against, unless a query
    #   carries its own `datasource` block
    # @param queries [Array<Hash>] the datasource-specific query payloads
    # @param from [Time, Date, String, Numeric, nil] window lower bound
    # @param to [Time, Date, String, Numeric, nil] window upper bound
    # @param last [Numeric, nil] trailing window in seconds
    # @param now [Time] clock reference, injectable for tests
    # @return [Grafana::QueryResult]
    # @raise [Grafana::Client::Error] when no query is given, or the window has no lower bound
    def run(datasource_uid:, queries:, from: nil, to: nil, last: nil, now: Time.now)
      raise Client::Error, 'a query request needs at least one query' if Array(queries).empty?

      start_time, end_time = bounds(from: from, to: to, last: last, now: now)

      payload = call do
        ds_api.query(
          metric_request: Grafana::Api::Models::MetricRequest.new(
            from: start_time, to: end_time, queries: stamp(queries, datasource_uid)
          )
        ).data
      end

      QueryResult.from(payload)
    end

    private

    # Grafana relative expressions pass through; everything else becomes epoch milliseconds.
    # The endpoint takes strings on both sides, so the pair is stringified at the end.
    def bounds(from:, to:, last:, now:)
      return [from.to_s, to.to_s] if relative?(from) && relative?(to)

      Coerce.window(from: from, to: to, last: last, now: now).map(&:to_s)
    end

    def relative?(value)
      value.is_a?(String) && value.start_with?('now')
    end

    # Each query needs a refId (the key its results come back under) and a datasource. Callers
    # who supplied either keep theirs — this only fills the blanks.
    def stamp(queries, datasource_uid)
      Array(queries).each_with_index.map do |query, index|
        entry = query.transform_keys(&:to_s)
        entry['refId'] ||= REF_IDS[index] || "Q#{index}"
        entry['datasource'] ||= { 'uid' => datasource_uid }
        entry
      end
    end

    def ds_api
      sub(Grafana::Api::Ds)
    end

    public :run
  end
end

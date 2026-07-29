# frozen_string_literal: true

module Grafana
  # Base class for every business domain (dashboards, folders, datasources, alerting, …).
  #
  # It owns what every domain shares: reaching the raw transport, resolving the transport
  # sub-clients, and funnelling every `grafana-api` failure through the single
  # {Grafana::Client::Error} surface.
  #
  # Two transport rough edges are absorbed here:
  #
  # - **the missing accessors** — `Api::Dashboards::Uid`, `Api::Datasources::Uid` and their 38
  #   siblings are generated as classes but their parent exposes no accessor, so {#sub} builds
  #   them;
  # - **the four accessors that raise** — `client.dashboard`, `client.public`,
  #   `client.cloudmigration` and `client.groupsync` call `.new` on what is only a Zeitwerk
  #   namespace, because those URL segments carry no operation of their own. Domains reach past
  #   them with {#sub} too.
  #
  # Note what is deliberately *not* absorbed: Grafana answers an empty list with `200` and an
  # empty array, so {#collection} does not normalise 404s away. A 404 on a list means a wrong
  # path or a missing base URL prefix, and must stay loud.
  class Resource
    # @param client [Grafana::Client]
    def initialize(client)
      @client = client
      @subs = {}
    end

    protected

    # @return [Grafana::Client]
    attr_reader :client

    # @return [Grafana::Api::Connection] the single HTTP choke-point
    def connection
      client.connection
    end

    # Build (and memoise) a transport sub-client.
    #
    # @param klass [Class] e.g. `Grafana::Api::Dashboards::Uid`
    # @return [Object] an instance bound to this client's connection
    def sub(klass)
      @subs[klass] ||= klass.new(connection)
    end

    # List semantics. No 404 normalisation — see the class note.
    def collection
      yield
    rescue Grafana::Api::ApiError => e
      raise translate(e)
    end

    # Single-object semantics: a 404 means genuinely not found.
    # @param what [String] noun used in the NotFound message (e.g. "dashboard")
    def one(what)
      yield
    rescue Grafana::Api::ApiError => e
      raise Client::NotFound, "#{what} not found" if e.status == 404

      raise translate(e)
    end

    # Write/other semantics.
    def call
      yield
    rescue Grafana::Api::ApiError => e
      raise translate(e)
    end

    # Maps a transport error onto the gem's error surface. Raised inside a `rescue` by the
    # callers above, so Ruby sets `#cause` to the original transport error.
    def translate(error)
      case error.status
      when 401
        Client::Unauthorized.new(
          'Grafana rejected the credential (401): check GRAFANA_TOKEN, or GRAFANA_USER / GRAFANA_PASSWORD'
        )
      when 403
        Client::Forbidden.new(
          'permission denied by Grafana (403): the credential is authenticated but its role ' \
          'does not allow this operation — grant it in the organization or RBAC settings'
        )
      else
        Client::Error.new(detailed_message(error))
      end
    end

    # Grafana explains a 4xx in the response body (`{"message": "dial tcp: connection refused"}`),
    # while the transport's own message is only ever "HTTP 400". Surfacing the body turns an
    # opaque status into something a caller can act on.
    def detailed_message(error)
      detail = message_from(error.body)

      detail ? "#{error.message}: #{detail}" : error.message
    end

    def message_from(body)
      parsed = as_hash(body)

      return nil unless parsed

      value = parsed['message'] || parsed['error']
      value unless value.nil? || value.to_s.empty?
    end

    # The body arrives already parsed on some paths and as raw JSON on others; anything else
    # (an HTML error page, an empty body) simply carries no message to surface.
    def as_hash(body)
      return body if body.is_a?(Hash)
      return nil unless body.is_a?(String)

      parsed = begin
        JSON.parse(body)
      rescue StandardError
        nil
      end

      parsed if parsed.is_a?(Hash)
    end

    # Transparent pagination over the `page`/`limit` scheme Grafana uses. Fetches fixed-size
    # pages until a short or empty one and returns a lazy Enumerator over the flattened items.
    # The block receives `(page, limit)` and returns that page's array.
    #
    # Grafana pages are **1-based**, unlike OpenObserve's 0-based item offsets — asking for
    # page 0 silently returns the first page again, which would loop forever.
    #
    # @param limit [Integer] page size
    # @yieldparam page [Integer] 1-based page number
    # @yieldparam limit [Integer] page size
    # @return [Enumerator]
    def paginate(limit: 100)
      Enumerator.new do |yielder|
        page = 1
        loop do
          batch = yield(page, limit)
          break if batch.nil? || batch.empty?

          batch.each { |item| yielder << item }
          break if batch.size < limit

          page += 1
        end
      end
    end
  end
end

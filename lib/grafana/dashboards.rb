# frozen_string_literal: true

module Grafana
  # Dashboards.
  #
  # Two transport shapes are absorbed here. Listing dashboards is not a `/dashboards` call at
  # all — Grafana has no such endpoint — it is a `/search` restricted to `type=dash-db`. And
  # reading, deleting or versioning one goes through `Api::Dashboards::Uid`, a nested class the
  # generator exposes no accessor for.
  class Dashboards < Resource
    # The `type` value `/search` uses for dashboards.
    SEARCH_TYPE = 'dash-db'

    # @param query [String, nil] free-text match on the title
    # @param folder_uids [Array<String>, nil] restrict to these folders
    # @param tag [Array<String>, nil] restrict to these tags
    # @param starred [Boolean, nil] restrict to starred dashboards
    # @return [Array<Grafana::Dashboard>]
    def list(query: nil, folder_uids: nil, tag: nil, starred: nil, limit: nil, page: nil)
      payload = collection do
        search_api.list(
          query: query, type: SEARCH_TYPE, folder_uids: folder_uids,
          tag: tag, starred: starred, limit: limit, page: page
        ).data
      end

      Array(payload).map { |hit| Dashboard.from(hit) }
    end

    # Fetch one dashboard, panels included.
    #
    # Grafana answers with a `{dashboard:, meta:}` envelope; the panel definition is what callers
    # want, so it is unwrapped here — the envelope's `meta` stays reachable through {#get_with_meta}.
    #
    # @param uid [String] dashboard uid
    # @return [Grafana::Dashboard]
    # @raise [Grafana::Client::NotFound]
    def get(uid)
      envelope = get_with_meta(uid)

      Dashboard.from(envelope['dashboard'] || envelope)
    end

    # The full `{dashboard:, meta:}` envelope — `meta` carries the folder, the permissions and
    # the provisioning state, none of which live inside the dashboard itself.
    #
    # @param uid [String] dashboard uid
    # @return [Hash]
    # @raise [Grafana::Client::NotFound]
    def get_with_meta(uid)
      payload = one('dashboard') { by_uid.get(uid: uid).data }

      Record.normalize(payload)
    end

    # Create or update a dashboard.
    #
    # @param dashboard [Hash] the panel definition; omit its `id` to create, keep it to update
    # @param folder_uid [String, nil] destination folder; nil means the root
    # @param message [String, nil] the version message shown in the dashboard's history
    # @param overwrite [Boolean] accept a version conflict and overwrite anyway
    # @return [Grafana::Dashboard] the save result (uid, version, url — not the panels)
    def save(dashboard, folder_uid: nil, message: nil, overwrite: false)
      payload = call do
        root_api.db(
          save_dashboard_command: Grafana::Api::Models::SaveDashboardCommand.new(
            dashboard: dashboard, folder_uid: folder_uid, message: message, overwrite: overwrite
          )
        ).data
      end

      Dashboard.from(payload)
    end

    # @param uid [String] dashboard uid
    # @return [void]
    def delete(uid)
      call { by_uid.delete(uid: uid) }
      nil
    end

    # @param uid [String] dashboard uid
    # @return [Array<Grafana::Record>] the dashboard's version history
    def versions(uid, limit: nil, start: nil)
      payload = collection { by_uid.versions(uid: uid, limit: limit, start: start).data }

      Array(payload).map { |version| Record.from(version) }
    end

    # Roll a dashboard back to one of its earlier versions.
    #
    # @param uid [String] dashboard uid
    # @param version [Integer] the version to restore
    # @return [Grafana::Dashboard]
    def restore(uid, version)
      payload = call do
        by_uid.restore(
          uid:                               uid,
          restore_dashboard_version_command: Grafana::Api::Models::RestoreDashboardVersionCommand.new(version: version)
        ).data
      end

      Dashboard.from(payload)
    end

    # @return [Array<String>] every tag in use, across all dashboards
    def tags
      payload = collection { root_api.tags.data }

      Array(payload).map { |tag| Record.normalize(tag)['term'] }
    end

    private

    def root_api
      sub(Grafana::Api::Dashboards)
    end

    # `Api::Dashboards::Uid` is generated but its parent exposes no accessor for it.
    def by_uid
      sub(Grafana::Api::Dashboards::Uid)
    end

    # Listing dashboards is a `/search` call: Grafana has no `GET /api/dashboards`.
    def search_api
      sub(Grafana::Api::Search)
    end

    public :list, :get, :get_with_meta, :save, :delete, :versions, :restore, :tags
  end
end

# frozen_string_literal: true

module Grafana
  # Search across dashboards and folders — the endpoint behind Grafana's search bar, and the
  # only way to list dashboards at all (there is no `GET /api/dashboards`).
  #
  # Hits come back as a flat list mixing both kinds, told apart by their `type`. They are mapped
  # onto the matching value object here, so a caller can pattern-match on the class instead of
  # re-reading a string field.
  class Search < Resource
    # Default page size for {#each}.
    DEFAULT_PAGE_SIZE = 100
    # The `type` value for dashboards.
    TYPE_DASHBOARD = 'dash-db'
    # The `type` value for folders.
    TYPE_FOLDER = 'dash-folder'

    # @param query [String, nil] free-text match on the title
    # @param type [String, nil] restrict to {TYPE_DASHBOARD} or {TYPE_FOLDER}
    # @param tag [Array<String>, nil] restrict to these tags
    # @param folder_uids [Array<String>, nil] restrict to these folders
    # @param starred [Boolean, nil] restrict to starred items
    # @return [Array<Grafana::Dashboard, Grafana::Folder>]
    def run(query: nil, type: nil, tag: nil, folder_uids: nil, starred: nil,
            limit: nil, page: nil, sort: nil)
      payload = collection do
        search_api.list(
          query: query, type: type, tag: tag, folder_uids: folder_uids,
          starred: starred, limit: limit, page: page, sort: sort
        ).data
      end

      Array(payload).map { |hit| wrap(hit) }
    end

    # Auto-paginating iteration over every hit.
    #
    # @param page_size [Integer] hits per request
    # @return [Enumerator] lazy; nothing is fetched until consumed
    def each(page_size: DEFAULT_PAGE_SIZE, **options, &block)
      enum = paginate(limit: page_size) do |page, limit|
        run(page: page, limit: limit, **options)
      end

      block ? enum.each(&block) : enum
    end

    # @return [Array] every hit, materialised
    def all(...)
      each(...).to_a
    end

    # @return [Array<Grafana::Dashboard>]
    def dashboards(**)
      run(**, type: TYPE_DASHBOARD)
    end

    # @return [Array<Grafana::Folder>]
    def folders(**)
      run(**, type: TYPE_FOLDER)
    end

    private

    # A hit with no `type` (or an unknown one) is a dashboard: `/search` only ever returns those
    # two kinds, and folders always say so.
    def wrap(hit)
      normalized = Record.normalize(hit)

      normalized['type'] == TYPE_FOLDER ? Folder.from(normalized) : Dashboard.from(normalized)
    end

    def search_api
      sub(Grafana::Api::Search)
    end

    public :run, :each, :all, :dashboards, :folders
  end
end

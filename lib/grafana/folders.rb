# frozen_string_literal: true

module Grafana
  # Folders — the containers dashboards and alert rules are filed under.
  #
  # Grafana addresses a folder by its **uid**, not by its numeric id: the id is legacy and is
  # being retired. Every method here takes the uid.
  class Folders < Resource
    # Default page size for {#each}.
    DEFAULT_PAGE_SIZE = 100

    # @param limit [Integer, nil] maximum folders returned
    # @param page [Integer, nil] 1-based page number
    # @param parent_uid [String, nil] restrict to the children of one folder
    # @param permission [String, nil] "View" or "Edit"
    # @return [Array<Grafana::Folder>]
    def list(limit: nil, page: nil, parent_uid: nil, permission: nil)
      payload = collection do
        folders_api.list(limit: limit, page: page, parent_uid: parent_uid, permission: permission).data
      end

      Array(payload).map { |folder| Folder.from(folder) }
    end

    # Auto-paginating iteration over every folder.
    #
    # @param page_size [Integer] folders per request
    # @return [Enumerator<Grafana::Folder>] lazy; nothing is fetched until consumed
    def each(page_size: DEFAULT_PAGE_SIZE, parent_uid: nil, &block)
      enum = paginate(limit: page_size) do |page, limit|
        list(page: page, limit: limit, parent_uid: parent_uid)
      end

      block ? enum.each(&block) : enum
    end

    # @return [Array<Grafana::Folder>] every folder, materialised
    def all(...)
      each(...).to_a
    end

    # @param uid [String] folder uid
    # @return [Grafana::Folder]
    # @raise [Grafana::Client::NotFound]
    def get(uid)
      Folder.from(one('folder') { folders_api.get(folder_uid: uid).data })
    end

    # @param attributes [Hash] title:, uid:, parent_uid:, description:
    # @return [Grafana::Folder]
    def create(**attributes)
      payload = call do
        folders_api.create(
          create_folder_command: Grafana::Api::Models::CreateFolderCommand.new(**attributes)
        ).data
      end

      Folder.from(payload)
    end

    # @param uid [String] folder uid
    # @param attributes [Hash] fields to change (title:, version:, overwrite:)
    # @return [Grafana::Folder]
    def update(uid, **attributes)
      payload = call do
        folders_api.update(
          folder_uid:            uid,
          update_folder_command: Grafana::Api::Models::UpdateFolderCommand.new(**attributes)
        ).data
      end

      Folder.from(payload)
    end

    # @param uid [String] folder uid
    # @param force [Boolean] also delete the alert rules the folder holds; without it Grafana
    #   refuses to delete a folder that still has any
    # @return [void]
    def delete(uid, force: false)
      call { folders_api.delete(folder_uid: uid, force_delete_rules: force) }
      nil
    end

    # What the folder holds, per kind (dashboards, alert rules, library elements).
    #
    # @param uid [String] folder uid
    # @return [Hash]
    def counts(uid)
      one('folder') { folders_api.counts(folder_uid: uid).data }
    end

    private

    def folders_api
      sub(Grafana::Api::Folders)
    end

    public :list, :each, :all, :get, :create, :update, :delete, :counts
  end
end

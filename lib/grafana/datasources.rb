# frozen_string_literal: true

module Grafana
  # Datasources.
  #
  # Grafana splits this surface across three transport classes: listing and creating live on
  # `Api::Datasources`, everything addressed by uid on `Api::Datasources::Uid`, and the
  # lookup-by-name on `Api::Datasources::Name`. Only the first has an accessor; the other two
  # are reached through {Resource#sub}. Here it reads as one domain.
  class Datasources < Resource
    # @return [Array<Grafana::Datasource>]
    def list
      payload = collection { root_api.list.data }

      Array(payload).map { |datasource| Datasource.from(datasource) }
    end

    # @param uid [String] datasource uid
    # @return [Grafana::Datasource]
    # @raise [Grafana::Client::NotFound]
    def get(uid)
      Datasource.from(one('datasource') { by_uid.get(uid: uid).data })
    end

    # Look one up by its display name — a distinct endpoint, not a filter over {#list}.
    #
    # @param name [String] datasource name
    # @return [Grafana::Datasource]
    # @raise [Grafana::Client::NotFound]
    def by_name(name)
      Datasource.from(one('datasource') { name_api.get(name: name).data })
    end

    # @param attributes [Hash] name:, type:, url:, access:, json_data:, …
    # @return [Grafana::Datasource]
    def create(**attributes)
      payload = call do
        root_api.create(
          add_data_source_command: Grafana::Api::Models::AddDataSourceCommand.new(**attributes)
        ).data
      end

      Datasource.from(unwrap(payload))
    end

    # @param uid [String] datasource uid
    # @param attributes [Hash] fields to change
    # @return [Grafana::Datasource]
    def update(uid, **attributes)
      payload = call do
        by_uid.update(
          uid:                        uid,
          update_data_source_command: Grafana::Api::Models::UpdateDataSourceCommand.new(**attributes)
        ).data
      end

      Datasource.from(unwrap(payload))
    end

    # @param uid [String] datasource uid
    # @return [void]
    def delete(uid)
      call { by_uid.delete(uid: uid) }
      nil
    end

    # Ask Grafana to probe the datasource — the same check the "Save & test" button runs.
    #
    # @param uid [String] datasource uid
    # @return [Grafana::Record] carrying at least `status` and `message`
    def health(uid)
      Record.from(one('datasource') { by_uid.health(uid: uid).data })
    end

    private

    # Writes answer with a `{datasource:, id:, message:, name:}` envelope rather than the object
    # itself, so `create(...).uid` would be nil without this. Reads answer with the bare object,
    # hence the fallback.
    def unwrap(payload)
      normalized = Record.normalize(payload)

      normalized['datasource'] || normalized
    end

    def root_api
      sub(Grafana::Api::Datasources)
    end

    def by_uid
      sub(Grafana::Api::Datasources::Uid)
    end

    def name_api
      sub(Grafana::Api::Datasources::Name)
    end

    public :list, :get, :by_name, :create, :update, :delete, :health
  end
end

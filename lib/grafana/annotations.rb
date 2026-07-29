# frozen_string_literal: true

module Grafana
  # Annotations — the events overlaid on a panel's time axis (deploys, incidents, maintenance).
  #
  # Every timestamp here is milliseconds since the epoch on the wire; callers pass Time, Date,
  # String or epoch seconds and {Grafana::Coerce} does the conversion.
  class Annotations < Resource
    # @param from [Time, Date, String, Numeric, nil] window lower bound
    # @param to [Time, Date, String, Numeric, nil] window upper bound; defaults to now
    # @param last [Numeric, nil] trailing window in seconds, e.g. `3600`
    # @param tags [Array<String>, nil] restrict to these tags
    # @param match_any [Boolean, nil] match any tag instead of all of them
    # @param now [Time] clock reference, injectable for tests
    # @return [Array<Grafana::Annotation>]
    # @raise [Grafana::Client::Error] when the window has no lower bound
    def list(from: nil, to: nil, last: nil, tags: nil, type: nil, limit: nil,
             dashboard_uid: nil, panel_id: nil, match_any: nil, now: Time.now)
      start_time, end_time = Coerce.window(from: from, to: to, last: last, now: now)

      payload = collection do
        annotations_api.list(
          from: start_time, to: end_time, tags: tags, type: type, limit: limit,
          dashboard_uid: dashboard_uid, panel_id: panel_id, match_any: match_any
        ).data
      end

      Array(payload).map { |annotation| Annotation.from(annotation) }
    end

    # @param text [String] the annotation body
    # @param time [Time, Date, String, Numeric, nil] when it happened; defaults to server-side now
    # @param time_end [Time, Date, String, Numeric, nil] end of a region annotation
    # @param tags [Array<String>, nil]
    # @return [Grafana::Annotation]
    def create(text:, time: nil, time_end: nil, tags: nil, dashboard_uid: nil, panel_id: nil)
      payload = call do
        annotations_api.create(
          post_annotations_cmd: Grafana::Api::Models::PostAnnotationsCmd.new(
            text: text, time: Coerce.millis(time), time_end: Coerce.millis(time_end),
            tags: tags, dashboard_uid: dashboard_uid, panel_id: panel_id
          )
        ).data
      end

      Annotation.from(payload)
    end

    # @param id [Integer] annotation id — annotations are addressed by id, they carry no uid
    # @param attributes [Hash] text:, tags:, time:, time_end:
    # @return [Grafana::Annotation]
    def update(id, **attributes)
      attributes[:time]     = Coerce.millis(attributes[:time]) if attributes.key?(:time)
      attributes[:time_end] = Coerce.millis(attributes[:time_end]) if attributes.key?(:time_end)

      payload = call do
        annotations_api.update(
          annotation_id:          id,
          update_annotations_cmd: Grafana::Api::Models::UpdateAnnotationsCmd.new(**attributes)
        ).data
      end

      Annotation.from(payload)
    end

    # @param id [Integer] annotation id
    # @return [void]
    def delete(id)
      call { annotations_api.delete(annotation_id: id) }
      nil
    end

    # @return [Array<Grafana::Record>] the tags in use, with their counts
    def tags(tag: nil, limit: nil)
      payload = collection { annotations_api.tags(tag: tag, limit: limit).data }

      Array(Record.normalize(payload).dig('result', 'tags')).map { |entry| Record.from(entry) }
    end

    private

    def annotations_api
      sub(Grafana::Api::Annotations)
    end

    public :list, :create, :update, :delete, :tags
  end
end

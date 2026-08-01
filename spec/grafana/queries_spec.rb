# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Queries do
  subject(:queries) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:connection) { instance_double(Grafana::Api::Connection) }
  let(:now) { Time.utc(2026, 7, 29, 12, 0, 0) }

  before { allow(client).to receive(:connection).and_return(connection) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  # The request the transport was handed, whichever way it was called.
  def sent_request
    expect(connection).to have_received(:call) do |_method, _path, **options|
      return options[:body]
    end
  end

  describe '#run' do
    it 'sends the queries with a millisecond window as strings' do
      allow(connection).to receive(:call).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], last: 3600, now: now)

      request = sent_request
      expect(request.from).to eq ((now.to_i - 3600) * 1000).to_s
      expect(request.to).to eq (now.to_i * 1000).to_s
      expect(request.queries.first['expr']).to eq 'up'
    end

    it 'stamps each query with the datasource and a refId' do
      allow(connection).to receive(:call).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }, { 'expr' => 'down' }],
                  last: 60, now: now)

      sent = sent_request.queries
      expect(sent.map { |q| q['refId'] }).to eq %w[A B]
      expect(sent.map { |q| q.dig('datasource', 'uid') }).to eq %w[prom prom]
    end

    it 'leaves an explicit refId and datasource alone' do
      allow(connection).to receive(:call).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', last: 60, now: now,
                  queries: [{ 'expr' => 'up', 'refId' => 'Z', 'datasource' => { 'uid' => 'loki' } }])

      sent = sent_request.queries.first
      expect(sent['refId']).to eq 'Z'
      expect(sent.dig('datasource', 'uid')).to eq 'loki'
    end

    it 'accepts Grafana relative expressions untouched' do
      allow(connection).to receive(:call).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], from: 'now-6h', to: 'now')

      request = sent_request
      expect(request.from).to eq 'now-6h'
      expect(request.to).to eq 'now'
    end

    it 'posts to the query endpoint' do
      allow(connection).to receive(:call).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], last: 60, now: now)

      expect(connection).to have_received(:call).with(:POST, '/ds/query', hash_including(auth: %w[api_key basic]))
    end

    # The generated `QueryDataResponse` keys its frames under `Frames` and its error under
    # `Error` -- the exported Go names the OpenAPI document carries -- while Grafana answers
    # with `frames` and `error`. Deserialising into that model therefore drops every frame and
    # leaves an empty result no error explains. Asking the transport for the raw payload is what
    # keeps the data; `QueryResult` reads the envelope itself.
    it 'asks the transport for the raw payload, never the generated model' do
      allow(connection).to receive(:call).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], last: 60, now: now)

      expect(connection).to have_received(:call).with(anything, anything, hash_including(type: nil))
    end

    it 'returns a QueryResult carrying the frames Grafana sent' do
      frame = { 'schema' => { 'fields' => [{ 'name' => 'Time' }, { 'name' => 'up' }] } }
      allow(connection).to receive(:call).and_return(response('results' => { 'A' => { 'frames' => [frame] } }))

      result = queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], last: 60, now: now)

      expect(result).to be_a Grafana::QueryResult
      expect(result.frames_for('A')).to eq [frame]
    end

    it 'refuses an empty query list' do
      expect { queries.run(datasource_uid: 'prom', queries: [], last: 60, now: now) }
        .to raise_error Grafana::Client::Error, /at least one query/
    end
  end
end

# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Queries do
  subject(:queries) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::Ds) }
  let(:now) { Time.utc(2026, 7, 29, 12, 0, 0) }

  before { allow(Grafana::Api::Ds).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#run' do
    it 'sends the queries with a millisecond window as strings' do
      allow(api).to receive(:query).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], last: 3600, now: now)

      expect(api).to have_received(:query) do |args|
        request = args[:metric_request]
        expect(request.from).to eq ((now.to_i - 3600) * 1000).to_s
        expect(request.to).to eq (now.to_i * 1000).to_s
        expect(request.queries.first['expr']).to eq 'up'
      end
    end

    it 'stamps each query with the datasource and a refId' do
      allow(api).to receive(:query).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }, { 'expr' => 'down' }],
                  last: 60, now: now)

      expect(api).to have_received(:query) do |args|
        sent = args[:metric_request].queries
        expect(sent.map { |q| q['refId'] }).to eq %w[A B]
        expect(sent.map { |q| q.dig('datasource', 'uid') }).to eq %w[prom prom]
      end
    end

    it 'leaves an explicit refId and datasource alone' do
      allow(api).to receive(:query).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', last: 60, now: now,
                  queries: [{ 'expr' => 'up', 'refId' => 'Z', 'datasource' => { 'uid' => 'loki' } }])

      expect(api).to have_received(:query) do |args|
        sent = args[:metric_request].queries.first
        expect(sent['refId']).to eq 'Z'
        expect(sent.dig('datasource', 'uid')).to eq 'loki'
      end
    end

    it 'accepts Grafana relative expressions untouched' do
      allow(api).to receive(:query).and_return(response('results' => {}))

      queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], from: 'now-6h', to: 'now')

      expect(api).to have_received(:query) do |args|
        expect(args[:metric_request].from).to eq 'now-6h'
        expect(args[:metric_request].to).to eq 'now'
      end
    end

    it 'returns a QueryResult' do
      allow(api).to receive(:query).and_return(response('results' => { 'A' => { 'frames' => [] } }))

      result = queries.run(datasource_uid: 'prom', queries: [{ 'expr' => 'up' }], last: 60, now: now)

      expect(result).to be_a Grafana::QueryResult
      expect(result.frames_for('A')).to eq []
    end

    it 'refuses an empty query list' do
      expect { queries.run(datasource_uid: 'prom', queries: [], last: 60, now: now) }
        .to raise_error Grafana::Client::Error, /at least one query/
    end
  end
end

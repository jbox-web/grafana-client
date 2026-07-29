# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Search do
  subject(:search) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::Search) }

  before { allow(Grafana::Api::Search).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#run' do
    it 'passes the query through and maps hits by type' do
      allow(api).to receive(:list).and_return(
        response([{ 'uid' => 'a', 'type' => 'dash-db' }, { 'uid' => 'f', 'type' => 'dash-folder' }])
      )

      hits = search.run(query: 'cpu')

      expect(hits.map(&:class)).to eq [Grafana::Dashboard, Grafana::Folder]
      expect(api).to have_received(:list).with(hash_including(query: 'cpu'))
    end
  end

  describe '#each' do
    it 'walks every page lazily' do
      allow(api).to receive(:list).with(hash_including(page: 1, limit: 2))
                                  .and_return(response([{ 'uid' => 'a' }, { 'uid' => 'b' }]))
      allow(api).to receive(:list).with(hash_including(page: 2, limit: 2))
                                  .and_return(response([]))

      expect(search.each(page_size: 2).map(&:uid)).to eq %w[a b]
    end
  end

  describe '#dashboards' do
    it 'restricts the search to dashboards' do
      allow(api).to receive(:list).and_return(response([]))

      search.dashboards(query: 'cpu')

      expect(api).to have_received(:list).with(hash_including(type: 'dash-db'))
    end
  end

  describe '#folders' do
    it 'restricts the search to folders' do
      allow(api).to receive(:list).and_return(response([]))

      search.folders

      expect(api).to have_received(:list).with(hash_including(type: 'dash-folder'))
    end
  end
end

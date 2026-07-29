# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Folders do
  subject(:folders) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:api) { instance_double(Grafana::Api::Folders) }

  before { allow(Grafana::Api::Folders).to receive(:new).and_return(api) }

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#list' do
    it 'returns value objects' do
      allow(api).to receive(:list).and_return(response([{ 'uid' => 'a', 'title' => 'Ops' }]))

      expect(folders.list.map(&:uid)).to eq %w[a]
      expect(folders.list.first).to be_a Grafana::Folder
    end

    it 'passes the parent folder through' do
      allow(api).to receive(:list).and_return(response([]))

      folders.list(parent_uid: 'root')

      expect(api).to have_received(:list).with(hash_including(parent_uid: 'root'))
    end

    it 'tolerates a nil payload' do
      allow(api).to receive(:list).and_return(response(nil))

      expect(folders.list).to eq []
    end
  end

  describe '#each' do
    it 'walks every page' do
      allow(api).to receive(:list).with(hash_including(page: 1, limit: 2))
                                  .and_return(response([{ 'uid' => 'a' }, { 'uid' => 'b' }]))
      allow(api).to receive(:list).with(hash_including(page: 2, limit: 2))
                                  .and_return(response([{ 'uid' => 'c' }]))

      expect(folders.each(page_size: 2).map(&:uid)).to eq %w[a b c]
    end
  end

  describe '#get' do
    it 'fetches one folder' do
      allow(api).to receive(:get).and_return(response('uid' => 'a', 'title' => 'Ops'))

      expect(folders.get('a').title).to eq 'Ops'
    end

    it 'raises NotFound on 404' do
      allow(api).to receive(:get).and_raise(Grafana::Api::ApiError.new('nope', status: 404))

      expect { folders.get('ghost') }.to raise_error Grafana::Client::NotFound, /folder not found/
    end
  end

  describe '#create' do
    it 'builds the transport command from plain keys' do
      allow(api).to receive(:create).and_return(response('uid' => 'a'))

      expect(folders.create(title: 'Ops')).to be_a Grafana::Folder
      expect(api).to have_received(:create) do |args|
        expect(args[:create_folder_command].title).to eq 'Ops'
      end
    end
  end

  describe '#delete' do
    it 'returns nil rather than a transport response' do
      allow(api).to receive(:delete).and_return(response({}))

      expect(folders.delete('a')).to be_nil
      expect(api).to have_received(:delete).with(hash_including(folder_uid: 'a'))
    end
  end
end

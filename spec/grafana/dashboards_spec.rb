# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Dashboards do
  subject(:dashboards) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:root) { instance_double(Grafana::Api::Dashboards) }
  let(:by_uid) { instance_double(Grafana::Api::Dashboards::Uid) }
  let(:search) { instance_double(Grafana::Api::Search) }

  before do
    allow(Grafana::Api::Dashboards).to receive(:new).and_return(root)
    allow(Grafana::Api::Dashboards::Uid).to receive(:new).and_return(by_uid)
    allow(Grafana::Api::Search).to receive(:new).and_return(search)
  end

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#list' do
    it 'searches for dashboards only, never folders' do
      allow(search).to receive(:list).and_return(response([{ 'uid' => 'a' }]))

      expect(dashboards.list.map(&:uid)).to eq %w[a]
      expect(search).to have_received(:list).with(hash_including(type: 'dash-db'))
    end
  end

  describe '#get' do
    it 'reaches the nested Uid sub-client the generator gives no accessor for' do
      allow(by_uid).to receive(:get).and_return(response('dashboard' => { 'uid' => 'a' }))

      expect(dashboards.get('a')).to be_a Grafana::Dashboard
      expect(by_uid).to have_received(:get).with(uid: 'a')
    end

    it 'raises NotFound on 404' do
      allow(by_uid).to receive(:get).and_raise(Grafana::Api::ApiError.new('nope', status: 404))

      expect { dashboards.get('ghost') }.to raise_error Grafana::Client::NotFound, /dashboard not found/
    end
  end

  describe '#save' do
    it 'wraps the panel payload in the save command' do
      allow(root).to receive(:db).and_return(response('uid' => 'a'))

      dashboards.save({ 'title' => 'Ops' }, folder_uid: 'f1', message: 'why', overwrite: true)

      expect(root).to have_received(:db) do |args|
        command = args[:save_dashboard_command]
        expect(command.dashboard).to eq('title' => 'Ops')
        expect(command.folder_uid).to eq 'f1'
        expect(command.message).to eq 'why'
        expect(command.overwrite).to be true
      end
    end
  end

  describe '#delete' do
    it 'deletes by uid and returns nil' do
      allow(by_uid).to receive(:delete).and_return(response({}))

      expect(dashboards.delete('a')).to be_nil
    end
  end

  describe '#versions' do
    it 'lists the versions of one dashboard' do
      allow(by_uid).to receive(:versions).and_return(response([{ 'version' => 2 }]))

      expect(dashboards.versions('a').map { |v| v['version'] }).to eq [2]
    end
  end
end

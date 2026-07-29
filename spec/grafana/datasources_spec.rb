# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Datasources do
  subject(:datasources) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }
  let(:root) { instance_double(Grafana::Api::Datasources) }
  let(:by_uid) { instance_double(Grafana::Api::Datasources::Uid) }
  let(:by_name) { instance_double(Grafana::Api::Datasources::Name) }

  before do
    allow(Grafana::Api::Datasources).to receive(:new).and_return(root)
    allow(Grafana::Api::Datasources::Uid).to receive(:new).and_return(by_uid)
    allow(Grafana::Api::Datasources::Name).to receive(:new).and_return(by_name)
  end

  def response(data)
    Grafana::Api::Response.new(data: data, status: 200, headers: {})
  end

  describe '#list' do
    it 'returns value objects' do
      allow(root).to receive(:list).and_return(response([{ 'uid' => 'a', 'type' => 'prometheus' }]))

      expect(datasources.list.first).to be_a Grafana::Datasource
    end
  end

  describe '#get' do
    it 'fetches by uid' do
      allow(by_uid).to receive(:get).and_return(response('uid' => 'a'))

      expect(datasources.get('a').uid).to eq 'a'
    end

    it 'raises NotFound on 404' do
      allow(by_uid).to receive(:get).and_raise(Grafana::Api::ApiError.new('nope', status: 404))

      expect { datasources.get('ghost') }.to raise_error Grafana::Client::NotFound
    end
  end

  describe '#by_name' do
    it 'fetches by name, which is a distinct endpoint' do
      allow(by_name).to receive(:get).and_return(response('uid' => 'a', 'name' => 'Prom'))

      expect(datasources.by_name('Prom').uid).to eq 'a'
      expect(by_name).to have_received(:get).with(name: 'Prom')
    end
  end

  describe '#create' do
    it 'unwraps the {datasource:, id:, message:} envelope writes answer with' do
      allow(root).to receive(:create)
        .and_return(response('datasource' => { 'uid' => 'a', 'name' => 'Prom' }, 'id' => 65, 'message' => 'ok'))

      created = datasources.create(name: 'Prom', type: 'prometheus')

      expect(created.uid).to eq 'a'
      expect(created.name).to eq 'Prom'
    end
  end

  describe '#update' do
    it 'unwraps the same envelope' do
      allow(by_uid).to receive(:update).and_return(response('datasource' => { 'uid' => 'a' }))

      expect(datasources.update('a', name: 'Prom').uid).to eq 'a'
    end
  end

  describe '#health' do
    it 'checks one datasource' do
      allow(by_uid).to receive(:health).and_return(response('status' => 'OK'))

      expect(datasources.health('a')['status']).to eq 'OK'
    end
  end

  describe '#delete' do
    it 'returns nil' do
      allow(by_uid).to receive(:delete).and_return(response({}))

      expect(datasources.delete('a')).to be_nil
    end
  end
end

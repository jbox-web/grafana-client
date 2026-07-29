# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Resource do
  subject(:resource) { described_class.new(client) }

  let(:client) { Grafana::Client.new(url: 'https://grafana.example.org', token: 'tok') }

  def api_error(status, body: nil)
    Grafana::Api::ApiError.new("boom #{status}", status: status, body: body)
  end

  describe 'error translation' do
    it 'maps 401 onto Unauthorized with an actionable message' do
      expect { resource.send(:call) { raise api_error(401) } }
        .to raise_error Grafana::Client::Unauthorized, /GRAFANA_TOKEN/
    end

    it 'maps 403 onto Forbidden' do
      expect { resource.send(:call) { raise api_error(403) } }
        .to raise_error Grafana::Client::Forbidden, /permission denied/
    end

    it 'maps anything else onto the base Error' do
      expect { resource.send(:call) { raise api_error(500) } }
        .to raise_error Grafana::Client::Error, /boom 500/
    end

    it 'surfaces the message Grafana put in the response body' do
      expect { resource.send(:call) { raise api_error(400, body: { 'message' => 'dial tcp: refused' }) } }
        .to raise_error Grafana::Client::Error, /dial tcp: refused/
    end

    it 'parses a JSON body that arrived as a string' do
      expect { resource.send(:call) { raise api_error(400, body: '{"message":"bad input"}') } }
        .to raise_error Grafana::Client::Error, /bad input/
    end

    it 'falls back to the bare status when the body carries no message' do
      expect { resource.send(:call) { raise api_error(400, body: 'not json at all') } }
        .to raise_error Grafana::Client::Error, /boom 400/
    end

    it 'preserves the transport error as #cause' do
      resource.send(:call) { raise api_error(500) }
    rescue Grafana::Client::Error => e
      expect(e.cause).to be_a Grafana::Api::ApiError
    end

    it 'turns a 404 into NotFound for single-object semantics' do
      expect { resource.send(:one, 'folder') { raise api_error(404) } }
        .to raise_error Grafana::Client::NotFound, /folder not found/
    end

    it 'keeps a 404 loud for list semantics' do
      expect { resource.send(:collection) { raise api_error(404) } }
        .to raise_error Grafana::Client::Error
      expect { resource.send(:collection) { raise api_error(404) } }
        .not_to raise_error Grafana::Client::NotFound
    end
  end

  describe '#sub' do
    it 'builds and memoises a transport sub-client' do
      first = resource.send(:sub, Grafana::Api::Folders)

      expect(first).to be_a Grafana::Api::Folders
      expect(resource.send(:sub, Grafana::Api::Folders)).to be first
    end
  end

  describe '#paginate' do
    it 'walks 1-based pages until a short one' do
      pages = { 1 => [1, 2], 2 => [3] }

      result = resource.send(:paginate, limit: 2) { |page, _limit| pages[page] || [] }

      expect(result.to_a).to eq [1, 2, 3]
    end

    it 'stops on an empty page' do
      result = resource.send(:paginate, limit: 2) { |page, _| page == 1 ? [1, 2] : [] }

      expect(result.to_a).to eq [1, 2]
    end

    it 'is lazy — nothing is fetched until consumed' do
      called = false
      enum = resource.send(:paginate) do
        called = true
        []
      end

      expect(called).to be false
      enum.to_a
      expect(called).to be true
    end
  end
end

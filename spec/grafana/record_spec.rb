# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Grafana::Record do
  describe '.from' do
    it 'wraps a hash and stringifies its keys' do
      expect(described_class.from(uid: 'abc')['uid']).to eq 'abc'
    end

    it 'normalises a generated transport model through #to_hash' do
      model = Struct.new(:to_hash).new({ uid: 'abc', title: 'Ops' })

      record = described_class.from(model)

      expect(record['uid']).to eq 'abc'
      expect(record['title']).to eq 'Ops'
    end

    it 'treats nil as an empty payload' do
      expect(described_class.from(nil).to_h).to eq({})
    end
  end

  describe 'readers' do
    subject(:record) { described_class.from('id' => 3, 'uid' => 'abc') }

    it 'exposes id and uid' do
      expect(record.id).to eq 3
      expect(record.uid).to eq 'abc'
    end

    it 'reads any field by string or symbol' do
      expect(record[:uid]).to eq 'abc'
    end
  end

  describe 'equality' do
    it 'compares class and payload' do
      record = described_class.from('uid' => 'a')

      expect(record).to eq described_class.from('uid' => 'a')
      expect(record).not_to eq described_class.from('uid' => 'b')
      expect(record).not_to eq Grafana::Folder.from('uid' => 'a')
    end

    it 'hashes consistently with ==' do
      set = Set.new([described_class.from('uid' => 'a'), described_class.from('uid' => 'a')])

      expect(set.size).to eq 1
    end
  end
end

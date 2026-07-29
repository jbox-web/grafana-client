# frozen_string_literal: true

require 'spec_helper'
require_relative 'support/instance'

# The whole working set, driven against a disposable dockerized Grafana 13.0.1.
#
# This proves the wrapper end to end — the `/api` prefix it adds, native HTTP Basic, the nested
# sub-clients it reaches past, millisecond conversion, value-object mapping and the single error
# surface — against a live REST API. It WRITES, so it runs exclusively against the throwaway
# instance `Instance` spins up and tears down.
#
# Opt-in: the suite is tagged :e2e, which spec_helper excludes unless GRAFANA_E2E is set. The
# `rake spec:e2e` task sets it.
RSpec.describe 'the working set', :e2e do
  before(:all) do
    E2E::Instance.up
    @grafana = E2E::Instance.client
    @suffix  = Process.clock_gettime(Process::CLOCK_REALTIME, :nanosecond)
  end

  after(:all) { E2E::Instance.down }

  it 'drives folders, dashboards, annotations, datasources and alerting through the live API' do
    grafana = @grafana

    # SESSION — the organization is a property of the credential, resolved in one call.
    expect(grafana.organization_id).to eq 1

    # FOLDERS — create, read back, list.
    folder = grafana.folders.create(title: "canary-#{@suffix}")
    expect(folder.title).to eq "canary-#{@suffix}"
    expect(grafana.folders.get(folder.uid).uid).to eq folder.uid
    expect(grafana.folders.all.map(&:uid)).to include folder.uid

    # DASHBOARDS — save into that folder, fetch the panels back, list through /search.
    saved = grafana.dashboards.save(
      { 'title' => "canary-dash-#{@suffix}", 'panels' => [] },
      folder_uid: folder.uid, message: 'created by the e2e canary'
    )
    expect(saved.uid).not_to be_nil
    fetched = grafana.dashboards.get(saved.uid)
    expect(fetched.title).to eq "canary-dash-#{@suffix}"
    expect(fetched.panels).to eq []
    expect(grafana.dashboards.list.map(&:uid)).to include saved.uid
    expect(grafana.dashboards.versions(saved.uid)).not_to be_empty

    # SEARCH — the mixed listing is mapped onto the right value object per hit type.
    expect(grafana.search.run(query: "canary-dash-#{@suffix}").map(&:class)).to eq [Grafana::Dashboard]
    expect(grafana.search.folders.map(&:uid)).to include folder.uid

    # ANNOTATIONS — written with a Time, read back inside a window, mapped back to a Time.
    at = Time.now - 60
    annotation = grafana.annotations.create(text: "canary-#{@suffix}", time: at, tags: ['canary'])
    expect(annotation.id).not_to be_nil
    found = grafana.annotations.list(last: 3600, tags: ['canary'])
    expect(found.map(&:text)).to include "canary-#{@suffix}"
    expect(found.first.at).to be_within(2).of(at)

    # DATASOURCES — create, look up by name, probe health, delete.
    datasource = grafana.datasources.create(
      name: "canary-ds-#{@suffix}", type: 'prometheus', url: 'http://localhost:9090', access: 'proxy'
    )
    expect(grafana.datasources.by_name("canary-ds-#{@suffix}").uid).to eq datasource.uid
    # The datasource points at a Prometheus that is not there, so probing it fails — which is
    # the interesting case: Grafana answers 400 and the reason it gives must survive the trip
    # into this gem's error surface instead of being flattened to "HTTP 400".
    expect { grafana.datasources.health(datasource.uid) }
      .to raise_error(Grafana::Client::Error, /HTTP 400: .+/)
    expect(grafana.datasources.delete(datasource.uid)).to be_nil

    # ALERTING — a contact point through the provisioning API, left editable in the UI.
    point = grafana.alerting.contact_points.create(
      name: "canary-cp-#{@suffix}", type: 'email',
      settings: { 'addresses' => 'ops@example.org' }, editable: true
    )
    expect(grafana.alerting.contact_points.list(name: "canary-cp-#{@suffix}").map(&:name))
      .to include "canary-cp-#{@suffix}"
    expect(grafana.alerting.policies.get.receiver).not_to be_nil
    expect(grafana.alerting.mute_timings.list).to be_an Array
    expect(grafana.alerting.contact_points.delete(point.uid)).to be_nil

    # ERROR SURFACE — a missing object is a NotFound, a bad credential an Unauthorized. Both are
    # this gem's classes, never the transport's.
    expect { grafana.folders.get('does-not-exist') }.to raise_error Grafana::Client::NotFound
    expect { grafana.dashboards.get('does-not-exist') }.to raise_error Grafana::Client::NotFound
    expect do
      Grafana::Client.new(url: E2E::Instance::URL, user: 'admin', password: 'wrong').folders.list
    end.to raise_error Grafana::Client::Unauthorized

    # CLEANUP — deleting the folder takes the dashboard with it.
    expect(grafana.folders.delete(folder.uid, force: true)).to be_nil
    expect { grafana.folders.get(folder.uid) }.to raise_error Grafana::Client::NotFound
  end
end

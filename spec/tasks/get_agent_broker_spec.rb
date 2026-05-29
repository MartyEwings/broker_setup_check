require 'spec_helper'
require 'json'
require 'stringio'

describe 'get_agent_broker task' do
  let(:task_path) { File.expand_path('../../tasks/get_agent_broker.rb', __dir__) }
  let(:conf_path) { '/etc/puppetlabs/pxp-agent/pxp-agent.conf' }

  def run_task_with(config)
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(conf_path).and_return(config.to_json)

    captured = StringIO.new
    original_stdout = $stdout
    $stdout = captured
    begin
      load task_path
    ensure
      $stdout = original_stdout
    end

    JSON.parse(captured.string)
  end

  context 'with a single broker URI (typical compiler config)' do
    let(:uri) { 'wss://primary.example.com:8142/pcp2/' }

    it 'returns the URI in broker_uris and as broker_uri' do
      result = run_task_with('broker-ws-uris' => [uri])
      expect(result['broker_uris']).to eq([uri])
      expect(result['broker_uri']).to eq(uri)
    end
  end

  context 'with multiple broker URIs (HA configuration, replica listed first)' do
    let(:replica_uri) { 'wss://replica.example.com:8142/pcp2/' }
    let(:primary_uri) { 'wss://primary.example.com:8142/pcp2/' }
    let(:uris)        { [replica_uri, primary_uri] }

    it 'returns all URIs in broker_uris preserving order' do
      result = run_task_with('broker-ws-uris' => uris)
      expect(result['broker_uris']).to eq(uris)
    end

    it 'returns the first entry as broker_uri for legacy callers' do
      result = run_task_with('broker-ws-uris' => uris)
      expect(result['broker_uri']).to eq(replica_uri)
    end
  end

  context 'when broker-ws-uris is missing from the config' do
    it 'returns an empty list and a nil broker_uri' do
      result = run_task_with({})
      expect(result['broker_uris']).to eq([])
      expect(result['broker_uri']).to be_nil
    end
  end
end

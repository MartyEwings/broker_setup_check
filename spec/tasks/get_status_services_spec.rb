require 'spec_helper'
require 'json'
require 'stringio'
require 'net/http'

describe 'get_status_services task' do
  let(:task_path) { File.expand_path('../../tasks/get_status_services.rb', __dir__) }

  def stub_port(port, body:, code: '200')
    fake_http = instance_double(Net::HTTP)
    fake_resp = instance_double(Net::HTTPResponse, code: code, body: body)
    allow(Net::HTTP).to receive(:new).with('localhost', port).and_return(fake_http)
    allow(fake_http).to receive(:use_ssl=)
    allow(fake_http).to receive(:verify_mode=)
    allow(fake_http).to receive(:open_timeout=)
    allow(fake_http).to receive(:read_timeout=)
    allow(fake_http).to receive(:get).with('/status/v1/services').and_return(fake_resp)
  end

  def stub_port_refused(port)
    allow(Net::HTTP).to receive(:new).with('localhost', port).and_raise(Errno::ECONNREFUSED)
  end

  def run_task
    captured = StringIO.new
    original = $stdout
    $stdout = captured
    begin
      load task_path
    ensure
      $stdout = original
    end
    JSON.parse(captured.string)
  end

  context 'a healthy primary with all services running' do
    before(:each) do
      stub_port(8140, body: { 'puppetserver' => { 'state' => 'running' }, 'ca' => { 'state' => 'running' } }.to_json)
      stub_port(8081, body: { 'puppetdb-status' => { 'state' => 'running' } }.to_json)
      stub_port(4433, body: { 'classifier-service' => { 'state' => 'running' } }.to_json)
      stub_port(8143, body: { 'orchestrator-service' => { 'state' => 'running' } }.to_json)
    end

    it 'aggregates every service state across the four ports' do
      result = run_task
      expect(result['services']).to include(
        'puppetserver'         => 'running',
        'ca'                   => 'running',
        'puppetdb-status'      => 'running',
        'classifier-service'   => 'running',
        'orchestrator-service' => 'running',
      )
    end

    it 'reports no port errors' do
      result = run_task
      expect(result['errors']).to be_empty
    end
  end

  context 'a compiler that does not run console-services or orchestrator' do
    before(:each) do
      stub_port(8140, body: { 'puppetserver' => { 'state' => 'running' } }.to_json)
      stub_port(8081, body: { 'puppetdb-status' => { 'state' => 'running' } }.to_json)
      stub_port_refused(4433)
      stub_port_refused(8143)
    end

    it 'returns only the services that responded' do
      result = run_task
      expect(result['services']).to eq(
        'puppetserver'    => 'running',
        'puppetdb-status' => 'running',
      )
    end

    it 'records the unavailable ports under errors' do
      result = run_task
      expect(result['errors'].keys).to contain_exactly('4433', '8143')
      expect(result['errors']['4433']).to include('console-services')
      expect(result['errors']['8143']).to include('orchestrator')
    end
  end

  context 'a degraded service' do
    before(:each) do
      stub_port(8140, body: { 'puppetserver' => { 'state' => 'error' } }.to_json)
      stub_port_refused(8081)
      stub_port_refused(4433)
      stub_port_refused(8143)
    end

    it 'surfaces the non-running state verbatim' do
      result = run_task
      expect(result['services']['puppetserver']).to eq('error')
    end
  end

  context 'a non-200 HTTP response' do
    before(:each) do
      stub_port(8140, body: 'Service Unavailable', code: '503')
      stub_port_refused(8081)
      stub_port_refused(4433)
      stub_port_refused(8143)
    end

    it 'records the HTTP status under errors instead of crashing' do
      result = run_task
      expect(result['services']).to be_empty
      expect(result['errors']['8140']).to include('HTTP 503')
    end
  end
end

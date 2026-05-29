require 'spec_helper'
require 'json'
require 'stringio'

describe 'get_puppetdb_conf task' do
  let(:task_path) { File.expand_path('../../tasks/get_puppetdb_conf.rb', __dir__) }
  let(:conf_path) { '/etc/puppetlabs/puppet/puppetdb.conf' }

  def run_task_with_file(text)
    allow(File).to receive(:exist?).and_call_original
    allow(File).to receive(:exist?).with(conf_path).and_return(true)
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(conf_path).and_return(text)
    capture_task
  end

  def run_task_without_file
    allow(File).to receive(:exist?).and_call_original
    allow(File).to receive(:exist?).with(conf_path).and_return(false)
    capture_task
  end

  def capture_task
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

  context 'with a single primary in server_urls' do
    let(:conf) do
      <<~CONF
        [main]
        server_urls = https://primary.pe.local:8081
      CONF
    end

    it 'returns one URL' do
      result = run_task_with_file(conf)
      expect(result['present']).to be true
      expect(result['server_urls']).to eq(['https://primary.pe.local:8081'])
    end
  end

  context 'with an HA pair in server_urls' do
    let(:conf) do
      <<~CONF
        [main]
        server_urls = https://primary.pe.local:8081, https://replica.pe.local:8081
      CONF
    end

    it 'returns both URLs in order, trimmed' do
      result = run_task_with_file(conf)
      expect(result['server_urls']).to eq(['https://primary.pe.local:8081', 'https://replica.pe.local:8081'])
    end
  end

  context 'when the config file is absent' do
    it 'reports present=false and an empty list' do
      result = run_task_without_file
      expect(result['present']).to be false
      expect(result['server_urls']).to eq([])
    end
  end
end

require 'spec_helper'
require 'json'
require 'stringio'

describe 'get_puppet_conf task' do
  let(:task_path) { File.expand_path('../../tasks/get_puppet_conf.rb', __dir__) }
  let(:conf_path) { '/etc/puppetlabs/puppet/puppet.conf' }

  def run_task_with(text)
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(conf_path).and_return(text)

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

  context 'a typical PE compiler puppet.conf' do
    let(:conf) do
      <<~CONF
        [main]
        certname = comp1.pe.local
        server = primary.pe.local
        environment = production

        [agent]
        report = true
      CONF
    end

    it 'extracts certname, server, and environment' do
      result = run_task_with(conf)
      expect(result['certname']).to eq('comp1.pe.local')
      expect(result['server']).to eq('primary.pe.local')
      expect(result['environment']).to eq('production')
    end

    it 'preserves the raw section structure in sections' do
      result = run_task_with(conf)
      expect(result['sections']['main']['server']).to eq('primary.pe.local')
      expect(result['sections']['agent']['report']).to eq('true')
    end
  end

  context 'with [agent] overriding [main]' do
    let(:conf) do
      <<~CONF
        [main]
        server = primary.pe.local

        [agent]
        server = override.pe.local
      CONF
    end

    it 'resolves server to the [agent] value' do
      result = run_task_with(conf)
      expect(result['server']).to eq('override.pe.local')
    end
  end

  context 'with comments, blank lines, and primary_server' do
    let(:conf) do
      <<~CONF
        # PE-managed
        [main]
        primary_server = primary.pe.local

        ; legacy comment
        certname = comp.pe.local
      CONF
    end

    it 'ignores comments and surfaces primary_server' do
      result = run_task_with(conf)
      expect(result['primary_server']).to eq('primary.pe.local')
      expect(result['certname']).to eq('comp.pe.local')
    end
  end
end

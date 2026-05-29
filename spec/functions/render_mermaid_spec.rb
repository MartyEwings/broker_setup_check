require 'spec_helper'

describe 'broker_setup_check::render_mermaid' do
  let(:described_function) { subject }

  let(:healthy_model) do
    {
      'nodes' => [
        { 'name' => 'primary.pe.local', 'role' => 'primary' },
        { 'name' => 'comp1.pe.local',   'role' => 'pe_compiler' },
      ],
      'edges' => [
        {
          'from'     => 'comp1.pe.local',
          'kind'     => 'pcp',
          'valid'    => true,
          'actual'   => ['wss://primary.pe.local:8142/pcp2/'],
          'expected' => ['wss://primary.pe.local:8142/pcp2/'],
        },
      ],
    }
  end

  let(:drifted_model) do
    {
      'nodes' => [
        { 'name' => 'primary.pe.local', 'role' => 'primary' },
        { 'name' => 'comp2.pe.local',   'role' => 'pe_compiler' },
      ],
      'edges' => [
        {
          'from'     => 'comp2.pe.local',
          'kind'     => 'pcp',
          'valid'    => false,
          'actual'   => ['wss://comp2.pe.local:8142/pcp2/'],
          'expected' => ['wss://primary.pe.local:8142/pcp2/'],
        },
      ],
    }
  end

  it 'emits a flowchart header' do
    is_expected.to run.with_params(healthy_model).and_return(%r{\Aflowchart LR})
  end

  it 'uses the doubled-bracket shape for the primary node' do
    is_expected.to run.with_params(healthy_model).and_return(%r{primary_pe_local\[\["primary\.pe\.local})
  end

  it 'uses solid arrows and green stroke for valid edges' do
    result = described_function.execute(healthy_model)
    expect(result).to include('comp1_pe_local -->')
    expect(result).to include('linkStyle 0 stroke:#198754')
  end

  it 'uses dashed arrows and red stroke for drifted edges' do
    result = described_function.execute(drifted_model)
    expect(result).to include('comp2_pe_local -.->')
    expect(result).to include('linkStyle 0 stroke:#dc3545')
  end

  it 'emits classDef blocks for primary, compiler, legacy, and db roles' do
    result = described_function.execute(healthy_model)
    expect(result).to include('classDef primary')
    expect(result).to include('classDef compiler')
    expect(result).to include('classDef legacy')
    expect(result).to include('classDef db')
  end

  context 'with a services hash on a node (Phase 2 live-health)' do
    let(:model_all_running) do
      {
        'nodes' => [
          {
            'name'     => 'primary.pe.local',
            'role'     => 'primary',
            'services' => { 'puppetserver' => 'running', 'puppetdb-status' => 'running' },
          },
        ],
        'edges' => [],
      }
    end

    let(:model_one_degraded) do
      {
        'nodes' => [
          {
            'name'     => 'primary.pe.local',
            'role'     => 'primary',
            'services' => { 'puppetserver' => 'running', 'puppetdb-status' => 'error' },
          },
        ],
        'edges' => [],
      }
    end

    it 'adds no DEGRADED line when all services are running' do
      result = described_function.execute(model_all_running)
      expect(result).not_to include('DEGRADED')
    end

    it 'lists the non-running services on a degraded node' do
      result = described_function.execute(model_one_degraded)
      expect(result).to include('DEGRADED: puppetdb-status=error')
    end

    it 'leaves nodes without a services field unchanged (Phase 1 backward compat)' do
      result = described_function.execute(healthy_model)
      expect(result).not_to include('DEGRADED')
    end
  end
end

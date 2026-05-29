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
end

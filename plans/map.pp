# @summary Map a PE installation's topology and check compiler ↔ primary configuration.
#
# Discovers nodes via the `pe_status_check_role` fact (provided by
# puppetlabs/pe_status_check), runs read-only config probes on each infra
# node, and renders a Mermaid flowchart with edges coloured by whether the
# live configuration matches the expected topology.
#
# Returns `{ 'diagram' => <mermaid string>, 'model' => <structured topology> }`.
plan broker_setup_check::map() {
  # --- Discovery ---
  $role_rows = puppetdb_query('facts[certname,value]{ name = "pe_status_check_role" }')
  if $role_rows.empty {
    fail_plan('No nodes report fact pe_status_check_role; is puppetlabs/pe_status_check installed and enabled?')
  }

  $nodes_by_role = $role_rows.reduce({}) |$memo, $row| {
    $role     = $row['value']
    $cert     = $row['certname']
    $existing = $memo[$role] ? { undef => [], default => $memo[$role] }
    $memo + { $role => $existing + [$cert] }
  }

  $primaries = $nodes_by_role['primary']         ? { undef => [], default => $nodes_by_role['primary'] }
  $pe_comps  = $nodes_by_role['pe_compiler']     ? { undef => [], default => $nodes_by_role['pe_compiler'] }
  $leg_comps = $nodes_by_role['legacy_compiler'] ? { undef => [], default => $nodes_by_role['legacy_compiler'] }
  $databases = $nodes_by_role['pe_postgres']     ? { undef => [], default => $nodes_by_role['pe_postgres'] }
  $compilers = $pe_comps + $leg_comps

  if $primaries.empty {
    fail_plan('No primary node found (fact pe_status_check_role = "primary").')
  }

  # --- Probes (read-only) ---
  $probe_targets = ($primaries + $compilers + $databases).unique
  $broker_rs = run_task('broker_setup_check::get_agent_broker',    $probe_targets, '_catch_errors' => true)
  $puppet_rs = run_task('broker_setup_check::get_puppet_conf',     $probe_targets, '_catch_errors' => true)
  $pdb_rs    = run_task('broker_setup_check::get_puppetdb_conf',   $probe_targets, '_catch_errors' => true)
  $status_rs = run_task('broker_setup_check::get_status_services', $probe_targets, '_catch_errors' => true)

  $broker_by = $broker_rs.reduce({}) |$m, $r| { $m + { $r.target.name => $r } }
  $puppet_by = $puppet_rs.reduce({}) |$m, $r| { $m + { $r.target.name => $r } }
  $pdb_by    = $pdb_rs.reduce({})    |$m, $r| { $m + { $r.target.name => $r } }
  $status_by = $status_rs.reduce({}) |$m, $r| { $m + { $r.target.name => $r } }

  # --- Expected endpoints (any primary node is a valid target; covers HA replicas) ---
  $exp_pcp     = $primaries.map |$p| { "wss://${p}:8142/pcp2/" }
  $exp_pdb     = $primaries.map |$p| { "https://${p}:8081" }
  $exp_servers = $primaries

  # --- Build edges, one per (compiler, kind) ---
  $edges = $compilers.map |$c| {
    $br = $broker_by[$c]
    $pp = $puppet_by[$c]
    $pd = $pdb_by[$c]

    $pcp_uris = if $br and $br.ok {
      $list = $br.value['broker_uris']
      if $list {
        $list
      } else {
        [$br.value['broker_uri']]
      }
    } else {
      []
    }
    $servers = if $pp and $pp.ok {
      [$pp.value['server'], $pp.value['primary_server']].filter |$v| { $v != undef }
    } else {
      []
    }
    $pdb_urls = if $pd and $pd.ok {
      $list = $pd.value['server_urls']
      if $list {
        $list
      } else {
        []
      }
    } else {
      []
    }

    $pcp_valid    = $exp_pcp.any     |$e| { $e in $pcp_uris }
    $server_valid = $exp_servers.any |$e| { $e in $servers }
    $pdb_valid    = $exp_pdb.any     |$e| { $e in $pdb_urls }

    $pcp_edge    = { 'from' => $c, 'kind' => 'pcp',           'valid' => $pcp_valid,    'actual' => $pcp_uris, 'expected' => $exp_pcp }
    $server_edge = { 'from' => $c, 'kind' => 'puppet_server', 'valid' => $server_valid, 'actual' => $servers,  'expected' => $exp_servers }
    $pdb_edge    = { 'from' => $c, 'kind' => 'puppetdb',      'valid' => $pdb_valid,    'actual' => $pdb_urls, 'expected' => $exp_pdb }
    [$pcp_edge, $server_edge, $pdb_edge]
  }.flatten

  # --- Compose node list with role and live service health ---
  $nodes = ($primaries + $compilers + $databases).unique.map |$n| {
    $role = case $n {
      $primaries: { 'primary' }
      $pe_comps:  { 'pe_compiler' }
      $leg_comps: { 'legacy_compiler' }
      $databases: { 'pe_postgres' }
      default:    { 'unknown' }
    }
    $st = $status_by[$n]
    if $st and $st.ok {
      $services = $st.value['services']
      $errors   = $st.value['errors']
    } else {
      $services = {}
      $errors   = {}
    }
    $node = { 'name' => $n, 'role' => $role, 'services' => $services, 'errors' => $errors }
    $node
  }

  $model = { 'nodes' => $nodes, 'edges' => $edges }
  $diagram = broker_setup_check::render_mermaid($model)

  out::message("```mermaid\n${diagram}\n```")

  $output = { 'diagram' => $diagram, 'model' => $model }
  return $output
}

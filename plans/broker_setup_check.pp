# @summary Plan to confirm if the compiler broker services are correctly configured to connect to the Primary broker service
plan broker_setup_check::broker_setup_check(
  TargetSpec $compilers = puppetdb_query('inventory[certname]{ facts.pe_status_check_role = "pe_compiler" }').map |$r| { $r['certname'] },
) {
  $broker_results = run_task('broker_setup_check::get_agent_broker', $compilers)

  $primaries = puppetdb_query('inventory[certname]{ facts.pe_status_check_role = "primary" }').map |$r| { $r['certname'] }
  if $primaries.empty {
    fail_plan('No primary node found via fact pe_status_check_role = "primary"')
  }
  if $primaries.size > 1 {
    out::message("Warning: multiple primary nodes reported (${$primaries.join(', ')}); checking against all of them")
  }

  $expected_uris = $primaries.map |$p| { "wss://${p}:8142/pcp2/" }

  $results = $broker_results.map |$result| {
    $target = $result.target.name
    if $result.ok {
      $uris = $result.value['broker_uris'] ? {
        undef   => [$result.value['broker_uri']],
        default => $result.value['broker_uris'],
      }
      $matched = $expected_uris.any |$expected| { $expected in $uris }
      $entry = {
        'name'          => $target,
        'broker_uris'   => $uris,
        'expected_uris' => $expected_uris,
        'valid'         => $matched,
      }
      $entry
    } else {
      out::message("${target} errored with a message: ${result.error.message}")
      undef
    }
  }

  return $results
}

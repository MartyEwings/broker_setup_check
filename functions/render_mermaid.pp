# @summary Render a PE topology model as a Mermaid flowchart string.
#
# Model shape:
#   {
#     'nodes' => [ { 'name' => String, 'role' => String,
#                    'services' => Hash, 'errors' => Hash }, ... ],
#     'edges' => [ { 'from' => String, 'kind' => String,
#                    'valid' => Boolean, 'actual' => Array, 'expected' => Array }, ... ],
#   }
#
# Returns a `flowchart LR` block with primary/compiler/db node classes and
# linkStyle entries colouring each edge green (valid) or red-dashed (drift).
# When a node carries a non-empty `services` hash, services whose state is
# not `running` are surfaced as `DEGRADED: svc=state` in the node label.
function broker_setup_check::render_mermaid(Hash $model) >> String {
  $node_lines = $model['nodes'].map |$n| {
    $id = broker_setup_check::mermaid_id($n['name'])
    if $n['role'] == 'primary' {
      $open  = '[['
      $close = ']]'
      $class = 'primary'
    } elsif $n['role'] == 'pe_postgres' {
      $open  = '[('
      $close = ')]'
      $class = 'db'
    } elsif $n['role'] == 'legacy_compiler' {
      $open  = '['
      $close = ']'
      $class = 'legacy'
    } else {
      $open  = '['
      $close = ']'
      $class = 'compiler'
    }

    $services = $n['services']
    if $services and ! $services.empty {
      $degraded = $services.filter |$k, $v| { $v != 'running' }
      if $degraded.empty {
        $health_line = ''
      } else {
        $parts = $degraded.map |$k, $v| { "${k}=${v}" }
        $health_line = "<br/>DEGRADED: ${parts.join(', ')}"
      }
    } else {
      $health_line = ''
    }

    "  ${id}${open}\"${n['name']}<br/>(${n['role']})${health_line}\"${close}:::${class}"
  }.join("\n")

  $edge_acc = $model['edges'].reduce({ 'lines' => [], 'styles' => [], 'i' => 0 }) |$acc, $e| {
    $i       = $acc['i']
    $from_id = broker_setup_check::mermaid_id($e['from'])
    $primary = $e['expected'][0]
    $to_id   = broker_setup_check::mermaid_id($primary)

    if $e['actual'].empty {
      $actual = '(none)'
    } else {
      $actual = $e['actual'][0]
    }
    if $e['valid'] {
      $arrow  = '-->'
      $colour = '#198754'
    } else {
      $arrow  = '-.->'
      $colour = '#dc3545'
    }

    $line   = "  ${from_id} ${arrow}|\"${e['kind']}: ${actual}\"| ${to_id}"
    $style  = "  linkStyle ${i} stroke:${colour},stroke-width:2px"
    $merged = { 'lines' => $acc['lines'] + [$line], 'styles' => $acc['styles'] + [$style], 'i' => $i + 1 }
    $merged
  }
  $edge_block  = $edge_acc['lines'].join("\n")
  $style_block = $edge_acc['styles'].join("\n")

  $classdefs = "  classDef primary fill:#cfe2ff,stroke:#0d6efd,stroke-width:2px\n  classDef compiler fill:#e2e3e5,stroke:#6c757d\n  classDef legacy fill:#fff3cd,stroke:#ffc107\n  classDef db fill:#d1e7dd,stroke:#198754"

  "flowchart LR\n${node_lines}\n${edge_block}\n${style_block}\n${classdefs}"
}

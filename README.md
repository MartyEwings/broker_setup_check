# broker_setup_check

A first-step health check for a Puppet Enterprise installation: confirm that
the components of a deployed PE talk to each other the way they're supposed to,
and draw a live map of what's actually wired to what.

## Table of Contents

1. [Description](#description)
1. [Requirements](#requirements)
1. [Usage](#usage)
   1. [`broker_setup_check`](#broker_setup_check) — single broker check
   1. [`map`](#map) — full topology map
1. [Output](#output)

## Description

The module ships two Bolt plans:

- **`broker_setup_check::broker_setup_check`** — checks that the `pxp-agent` on
  every compiler is correctly configured to connect to the broker on the
  primary server. Misconfigured pxp-agent (compilers pointing at themselves or
  at other compilers) is one of the most common causes of upgrade and
  orchestration failures.

- **`broker_setup_check::map`** — discovers the full topology by reading the
  `pe_status_check_role` fact (provided by `puppetlabs/pe_status_check`), runs
  read-only probes against every PE infra node, and renders a Mermaid diagram
  showing every compiler ↔ primary connection (PCP, Puppet Server, PuppetDB)
  with edges coloured by whether the live configuration matches the expected
  topology. Also probes each node's `/status/v1/services` endpoints so the
  diagram highlights services that are running in a non-`running` state.

## Requirements

- Puppet Enterprise with `puppetlabs/pe_status_check` classified on infra
  nodes (default on modern PE installs — the module provides the
  `pe_status_check_role` fact used for discovery).
- A Bolt-capable workstation with PuppetDB access (typically the primary).
- Puppet `>= 7.0.0 < 10.0.0`.

## Usage

### `broker_setup_check`

```
bolt plan run broker_setup_check::broker_setup_check
```

No parameters required — compiler and primary nodes are discovered via
PuppetDB. Returns a list of `{ name, broker_uris, expected_uris, valid }`
hashes, one per compiler.

### `map`

```
bolt plan run broker_setup_check::map
```

Discovers every node carrying a `pe_status_check_role` fact (primary,
pe_compiler, legacy_compiler, pe_postgres), probes each for its PCP, Puppet
Server, and PuppetDB configuration, queries `/status/v1/services` on each
node for live service health, and returns
`{ diagram: <mermaid string>, model: <structured topology> }`. The plan also
prints the Mermaid block to the plan log so you can drop it directly into a
GitHub issue, GitLab ticket, or Markdown report.

## Output

Example output for a healthy two-compiler deployment with one drifted compiler:

```mermaid
flowchart LR
  primary_pe_local[["primary.pe.local<br/>(primary)"]]:::primary
  comp1_pe_local["comp1.pe.local<br/>(pe_compiler)"]:::compiler
  comp2_pe_local["comp2.pe.local<br/>(pe_compiler)"]:::compiler
  comp1_pe_local -->|"pcp: wss://primary.pe.local:8142/pcp2/"| primary_pe_local
  comp1_pe_local -->|"puppet_server: primary.pe.local"| primary_pe_local
  comp1_pe_local -->|"puppetdb: https://primary.pe.local:8081"| primary_pe_local
  comp2_pe_local -.->|"pcp: wss://comp2.pe.local:8142/pcp2/"| primary_pe_local
  comp2_pe_local -->|"puppet_server: primary.pe.local"| primary_pe_local
  comp2_pe_local -->|"puppetdb: https://primary.pe.local:8081"| primary_pe_local
  linkStyle 0 stroke:#198754,stroke-width:2px
  linkStyle 1 stroke:#198754,stroke-width:2px
  linkStyle 2 stroke:#198754,stroke-width:2px
  linkStyle 3 stroke:#dc3545,stroke-width:2px
  linkStyle 4 stroke:#198754,stroke-width:2px
  linkStyle 5 stroke:#198754,stroke-width:2px
  classDef primary fill:#cfe2ff,stroke:#0d6efd,stroke-width:2px
  classDef compiler fill:#e2e3e5,stroke:#6c757d
  classDef legacy fill:#fff3cd,stroke:#ffc107
  classDef db fill:#d1e7dd,stroke:#198754
```

Green solid edges = configured as expected. Red dashed edges = drift; the
edge label shows the value the agent currently reports.

When a node has one or more services in a non-`running` state, the node
label gains a `DEGRADED: svc=state` line — for example,
`primary.pe.local<br/>(primary)<br/>DEGRADED: puppetdb-status=error`. Ports
that don't respond (typical on compilers, which don't run console-services
or orchestrator) are silently elided and don't count as drift.

# Changelog

All notable changes to this project will be documented in this file.

## Release 0.3.0

**Features**
- New `broker_setup_check::map` plan: discovers every PE infra node via the
  `pe_status_check_role` fact, probes each for PCP / Puppet Server / PuppetDB
  configuration, and renders a Mermaid flowchart showing every compiler ↔
  primary connection with edges colour-coded by whether the live configuration
  matches the expected topology.
- New `get_puppet_conf` task — returns resolved agent-runtime `server`,
  `primary_server`, `certname`, and `environment` from `/etc/puppetlabs/puppet/puppet.conf`.
- New `get_puppetdb_conf` task — returns `server_urls` from
  `/etc/puppetlabs/puppet/puppetdb.conf`, or an empty list if the file is absent.
- New `broker_setup_check::render_mermaid` function — pure, unit-tested
  topology-to-Mermaid renderer with primary / compiler / legacy / db node
  shapes and green/red link styling.

**Bugfixes**

**Known Issues**
- Phase 1 only covers compiler ↔ primary connections derivable from local
  config files. Replica sync state, external Postgres connectivity, classifier
  rules, and orchestrator state will arrive in a follow-up phase.

## Release 0.2.0

**Features**
- Refresh `operatingsystem_support` for current PE: drop EOL CentOS 7 / Oracle 7 / Scientific 7 / Debian 10 / Ubuntu 18.04; add RHEL/CentOS/Oracle/AlmaLinux/Rocky 8 & 9, Debian 11 & 12, Ubuntu 20.04 / 22.04 / 24.04.
- Widen Puppet version requirement to `>= 7.0.0 < 10.0.0` (covers Puppet 7, 8, and 9).
- `get_agent_broker` task now returns the full `broker-ws-uris` list (`broker_uris`) in addition to the legacy first entry (`broker_uri`).
- Plan now checks the *expected* primary broker URI against the full list of configured broker URIs, so HA replica entries no longer cause false negatives.
- Plan fails fast when no primary is found and warns when more than one primary is reported.

**Bugfixes**
- Indexing `broker-ws-uris[0]` could misreport HA-configured agents whose first URI is the replica.

**Known Issues**

## Release 0.1.0

**Features**

**Bugfixes**

**Known Issues**

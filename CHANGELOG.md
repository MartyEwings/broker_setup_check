# Changelog

All notable changes to this project will be documented in this file.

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

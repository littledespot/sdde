# F0001 — SDDToolKitConfigService

F0001 names the `.sddtoolkit.json` reader boundary. [§9](../contracts/09-configuration.md)
owns its contract: the exact-file reader and its two public codes, the one immutable
`SDDToolKitConfigService` and its typed queries, and consumer-owned semantic validation (§9
introduction); the closed shape and decode rules
([§9.1](../contracts/09-configuration.md#91-required-configuration-shape)); the reader tests
([§9.2](../contracts/09-configuration.md#92-configuration-validation)); and configuration
evolution ([§9.5](../contracts/09-configuration.md#95-configuration-evolution)). The startup
routine's `locate_config`, `read_config` and `decode_config` steps are in the
[13.1 catalogue](../contracts/actions/13-01-bootstrap-configuration.md#engine-configuration).

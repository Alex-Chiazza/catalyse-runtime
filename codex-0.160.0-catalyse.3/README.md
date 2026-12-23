# Patched Codex for Windows services, per-worker sandbox

This is a Catalyse source build of Codex 0.160.0, not an official OpenAI release.
It keeps the catalyse.2 fix (commands start on the service's own window station)
and adds per-service sandbox principals for the elevated Windows sandbox.

Upstream, every elevated sandbox on a machine shares two local accounts,
`CodexSandboxOffline` and `CodexSandboxOnline`, one group `CodexSandboxUsers`,
and firewall rules and WFP filters with fixed names. Setting up the sandbox for a
second service resets the shared passwords and replaces the first service's rules
and filters. With several Catalyse workers on one server, the older workers' stored
passwords stop working and their accounts are locked out. The shared group also
lets one worker's commands read files that another worker granted to the group.

When `CODEX_WINDOWS_SANDBOX_OFFLINE_USER` and `CODEX_WINDOWS_SANDBOX_USERS_GROUP`
are set, for setup and at run time, this build instead:

- creates and uses only that account, in that group, with no unrestricted-network
  (online) account; a request for unrestricted network fails;
- names its firewall rules and derives its WFP filter keys from the account, so
  each account has its own and setting up one never changes another's;
- grants file access to that group only;
- passes both variables to the helper that reads and edits files for Codex
  (`AGENTS.md`, `apply_patch`, images), which starts with a cleared environment;
  without them the helper grants access to the shared group, and the worker's
  account cannot start it;
- never runs sandbox setup at run time: a missing, disabled or out-of-date setup
  fails closed, so a run never rotates a password the managing service stored;
- refuses a setup record that belongs to another account;
- adds `codex sandbox remove-managed`, which stops every process of the account,
  waits until no logon of it remains, and only then removes its firewall rules,
  WFP filters, profile, account and group.

Without the two variables the behaviour is upstream's. Network access for the
account goes through Codex's managed network proxy on a fixed loopback port
recorded in the setup marker. Restricted tokens, ACLs, private desktops and
process containment are unchanged.

The build also closes a gap in upstream's offline network block, for every
account, managed or not. Upstream relies on per-user Windows Firewall rules to
block loopback, but Windows Firewall does not apply them to traffic to the
host's own addresses. On Windows Server 2025 a sandbox account could open TCP
connections to `127.0.0.1` and to the host's LAN address, while its connections
to external addresses were blocked. When local binding is not allowed, setup
now adds WFP filters in the Codex sublayer that block the account from every
address of the host (the `IS_LOOPBACK` flag: `127.0.0.0/8`, `::1` and the
host's interface addresses). One higher-weight permit per proxy port keeps TCP
to `127.0.0.1` on that port open. The setup version is 6, so an older setup
counts as stale and is provisioned again. In the managed mode a failure to
install these filters fails setup; upstream setup keeps treating WFP as
best-effort.

The build uses the dev profile with debug symbols disabled (unoptimized), as
catalyse.2 did. Its larger size is intentional.

## Build and package

Use Windows x64, Rust 1.95.0 and VS2022 C++ Build Tools with the Windows SDK.
Clone the exact upstream commit from provenance.json, apply
`per-worker-sandbox.patch` with `git apply`, then run from codex-rs with the C++
build environment loaded:

    $env:CARGO_PROFILE_DEV_DEBUG = '0'
    $env:CARGO_PROFILE_TEST_DEBUG = '0'
    cargo build --locked -p codex-cli --bin codex
    cargo build --locked -p codex-windows-sandbox --bin codex-command-runner --bin codex-windows-sandbox-setup
    cargo test --locked -p codex-windows-sandbox --lib

The package is built from the pinned catalyse.2 package, whose files are the
official upstream files except the two catalyse.2 executables:

    ./New-CodexWindowsPackage.ps1 -BaseArchive <catalyse.2 zip> -Candidate <codex.exe> `
        -RunnerCandidate <codex-command-runner.exe> -SetupCandidate <codex-windows-sandbox-setup.exe> `
        -OutputDirectory <absolute-directory>

The script refuses different base, patch or binary hashes and any change to a
retained upstream file. It replaces exactly three executables, embeds notices and
provenance, and records hashes for all retained upstream files. The recipe does
not claim reproducible compiler output; different rebuild bytes require
verification and a deliberate pin update. Publish the ZIP at the manifest's
versioned release URL only after owner review and approval.

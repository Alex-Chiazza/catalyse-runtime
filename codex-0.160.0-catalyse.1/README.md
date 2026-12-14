# Patched Codex for Windows services

This is a Catalyse source build of Codex 0.160.0, not an official OpenAI release.
The upstream runtime created a private desktop on the current window station but
launched children on Winsta0, preventing PowerShell from starting in a service.
The patch queries and validates the current station for both private-desktop
launch paths. Failed queries fail closed. Desktop ACLs, restricted tokens,
filesystem/network restrictions and process containment remain unchanged.

The exact accepted binary uses the dev profile with debug symbols disabled
(unoptimized). Its larger size is intentional. An optimized rebuild requires a
new artifact hash and service acceptance before changing the pin.

provenance.json records source, patch, toolchain, binary hashes and acceptance.
service-window-station.patch includes the fix, regression and 159 local workspace
version normalizations required by the tag's Cargo.lock. External dependency
versions and checksums are unchanged. LICENSE and NOTICE are copied unchanged
from the pinned upstream commit.

## Build and package

Use Windows x64, Rust 1.95.0 and VS2022 C++ Build Tools with the Windows SDK.
Clone the exact upstream commit from provenance.json, apply the patch using
git apply, then run from codex-rs with the C++ build environment loaded:

    $env:CARGO_PROFILE_DEV_DEBUG = '0'
    $env:CARGO_PROFILE_TEST_DEBUG = '0'
    cargo build --locked -p codex-cli --bin codex

From the upstream repository root, run:

    just test -p codex-windows-sandbox --lib desktop::tests

Package the accepted binary using the official checksum-pinned upstream archive:

    ./New-CodexWindowsPackage.ps1 -UpstreamArchive <archive.tar.gz> -Candidate <codex.exe> -OutputDirectory <absolute-directory>

The script refuses different archive, patch or binary hashes. It retains the
official helpers and layout, replaces exactly one executable, embeds notices
and provenance, and records hashes for all retained upstream files. ZIP entries
have a fixed order and timestamp. The recipe does not claim reproducible compiler
output; different rebuild bytes require verification and a deliberate pin update.

The Windows installer and native Windows CI probe share the archive pin in
deploy/windows/dependencies.json. CodexSettings.WindowsHash separately enforces
the executable hash. Linux keeps its official runtime. Publish the prepared ZIP
at the manifest's versioned release URL only after owner review and approval.

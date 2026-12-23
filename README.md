# catalyse-runtime

Runtime builds that the Catalyse Windows installer downloads. Catalyse itself is not in
this repository.

## codex-0.160.0-catalyse.3

A source build of [OpenAI Codex](https://github.com/openai/codex) 0.160.0 for Windows x64
for servers that run several Catalyse workers. **This is not an official OpenAI release.**
It changes two things:

- commands start on the service's own window station, as in catalyse.1;
- each worker can have its own sandbox account, group, firewall rules and network filters,
  so setting up one worker no longer breaks the others.

The archive is attached to the
[`codex-0.160.0-catalyse.3` release](https://github.com/Alex-Chiazza/catalyse-runtime/releases/tag/codex-0.160.0-catalyse.3):

| File | SHA-256 |
| --- | --- |
| `codex-0.160.0-catalyse.3-windows-x64.zip` | `8ab311a36ab6600597a36f24c0eae0732e153f9f66cffa7bbcd7d7306e5e49f4` |
| `bin/codex.exe` inside it | `6d523d43232bc68384ee791b2bda2bf193398bff02987630bd2afae6ff278dfd` |
| `codex-resources/codex-command-runner.exe` inside it | `b3dae40c145f41a578c490387cdd8a1aa04eb54a04fe26603e0d5a3b39e1ad4d` |
| `codex-resources/codex-windows-sandbox-setup.exe` inside it | `55866d3420c1123a15fbc41c84ceeb11b67e716c7149a80a95d6497b69c86282` |

[`codex-0.160.0-catalyse.3/`](codex-0.160.0-catalyse.3/) holds the patch, the provenance,
the build steps, the packaging script and the notices. `per-worker-sandbox.patch` applies
directly to the upstream commit and contains the catalyse.2 change. catalyse.2 was an
internal build. It has no release here, so the catalyse.2 link in `provenance.json` does
not work.

## codex-0.160.0-catalyse.1

A source build of [OpenAI Codex](https://github.com/openai/codex) 0.160.0 for Windows x64
with one fix: the upstream Windows sandbox launched child processes on `Winsta0` instead
of the current window station, so PowerShell could not start when Codex ran inside a
Windows service. **This is not an official OpenAI release.**

The archive is attached to the
[`codex-0.160.0-catalyse.1` release](https://github.com/Alex-Chiazza/catalyse-runtime/releases/tag/codex-0.160.0-catalyse.1):

| File | SHA-256 |
| --- | --- |
| `codex-0.160.0-catalyse.1-windows-x64.zip` | `ca8563b6ec4cf888d9a2ee61e780f790a1fc0f3b8769552e29340b8b87efba68` |
| `bin/codex.exe` inside it | `67b21da7070241cbc9622f95915058a3376b7b05b99373a0ae653181838bde50` |

The Catalyse installer checks both hashes and refuses anything else.

[`codex-0.160.0-catalyse.1/`](codex-0.160.0-catalyse.1/) holds the same notices and
provenance that the archive embeds:

- `service-window-station.patch`: the fix, its regression test and the lockfile version
  normalizations the upstream tag needs to build;
- `provenance.json`: upstream commit, patch, toolchain and hashes;
- `README.md`: how to rebuild and package it;
- `New-CodexWindowsPackage.ps1`: the packaging script;
- `LICENSE` and `NOTICE`: copied unchanged from the upstream commit.

## License

Codex is licensed under the Apache License 2.0 by OpenAI; see [LICENSE](LICENSE) and
the `NOTICE` file in each folder. The patches are offered under the same license.

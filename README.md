# catalyse-runtime

Runtime builds that the Catalyse Windows installer downloads. Catalyse itself is not in
this repository.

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
[NOTICE](codex-0.160.0-catalyse.1/NOTICE). The patch is offered under the same license.

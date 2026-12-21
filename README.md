# Bump Minimum Dependencies action

A GitHub Action that runs [bump-minimum-dependencies](https://github.com/heliophysicsPy/bump-minimum-dependencies) to raise the minimum allowed versions of a Python project's dependencies, extras and dependency groups in `pyproject.toml`.

The action only edits files. To open a pull request with the changes, add a step such as [peter-evans/create-pull-request](https://github.com/peter-evans/create-pull-request) after it, as in the example below.

## Example workflow

```yaml
name: Bump minimum dependencies

on:
  schedule:
    - cron: "0 6 1 * *"  # monthly
  workflow_dispatch:

permissions: {}

jobs:
  bump:
    runs-on: ubuntu-latest
    permissions:
      contents: write
      pull-requests: write
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - id: bump
        uses: heliophysicsPy/bump-minimum-deps-action@v1
      - if: steps.bump.outputs.changed == 'true'
        uses: peter-evans/create-pull-request@197560e40247a4a511e4a792e6dbcfbcabd37b03 # v8.1.4
        with:
          branch: bump-minimum-dependencies
          title: Bump minimum versions of dependencies
          commit-message: Bump minimum versions of dependencies
          body: ${{ steps.bump.outputs.pr-body }}
```

Pull requests opened with the default `GITHUB_TOKEN` don't trigger other workflows, such as tests. To run CI on them, give `create-pull-request` a `token` from a GitHub App or a fine-grained personal access token.

## Configuration

The recommended way to configure bump-minimum-dependencies is in the `[tool.bump-minimum-dependencies]` table of the project's `pyproject.toml`, so that the same settings apply locally and in CI:

```toml
[tool.bump-minimum-dependencies]
drop-months = 24
cooldown-months = 21
skip-package = ["numpy"]
```

The table requires bump-minimum-dependencies 0.6.0 or later.

An action input is passed to the CLI only when the workflow sets it, and then overrides the table, except for `drop-months` and `cooldown-months` set in the table for specific groups or extras. Boolean inputs add their flag only when `true`, so they can't turn off a setting made in the table; use `no-config: true` to ignore the table.

`pyproject-file`, `dry-run` and `lock` can't be set in the table, only as inputs.

## Inputs

List inputs take one value per line.

| Input | Default | Description |
|---|---|---|
| `version` | `0.6.0` | Version of bump-minimum-dependencies to run (0.6.0 or later, which is checked), or `latest`. |
| `working-directory` | `.` | Directory to run in. Paths in other inputs are relative to it. |
| `pyproject-file` | | Path to `pyproject.toml`. |
| `drop-months` | | Drop minor releases older than this many months ago. |
| `cooldown-months` | | Keep at least one minor release this old when possible. |
| `only-package` | | Update only these packages (list). |
| `skip-package` | | Do not update these packages (list). |
| `only-extra` | | Update only these extras (list). Implies `no-core`, `no-extras` and `no-groups`. |
| `skip-extra` | | Do not update these extras (list). |
| `only-group` | | Update only these dependency groups (list). Implies `no-core`, `no-extras` and `no-groups`. |
| `skip-group` | | Do not update these dependency groups (list). |
| `no-config` | `false` | Ignore the `[tool.bump-minimum-dependencies]` table. |
| `no-core` | `false` | Do not update core project dependencies. |
| `no-extras` | `false` | Do not update extras, except those given by `only-extra`. |
| `no-groups` | `false` | Do not update dependency groups, except those given by `only-group`. |
| `dry-run` | `false` | Print the `uv add` commands instead of running them. |
| `lock` | `false` | Also update `uv.lock`, if it was up to date. ⚠️ `uv lock` may run code from the project, so use this only for a repository you trust. |
| `bump-markers` | `false` | Also update a requirement with markers when it is its package's only requirement in the category. |
| `require-wheels` | `false` | Only choose releases with wheels for the lowest Python version allowed by `requires-python`. |
| `wheel-platform` | | Platforms to check for wheels with `require-wheels` (list). |
| `free-threaded` | `false` | With `require-wheels`, also require wheels for free-threaded CPython. |
| `verbosity` | | Logging verbosity: `debug`, `info`, `warning`, `error` or `critical`. |

See `bump-minimum-dependencies --help` for details.

## Outputs

| Output | Description |
|---|---|
| `changed` | `true` if `pyproject.toml` or `uv.lock` changed, otherwise `false`. Always `false` for a dry run. |
| `diff` | Unified diff of the changes to `pyproject.toml`. Changes to `uv.lock` are left out, because they can be too long for a pull request body. |
| `pr-body` | Markdown description of the changes for a pull request: the version of bump-minimum-dependencies used, the `pyproject.toml` diff, and whether `uv.lock` changed. Empty if nothing changed. |

The action also writes the diff, and whether `uv.lock` changed, or for a dry run the `uv add` commands, to the job summary.

## Requirements

The action installs [uv](https://docs.astral.sh/uv/) and runs bump-minimum-dependencies with Python 3.14, which uv downloads if needed, whatever the project's `requires-python`. It runs on Linux, macOS and Windows runners. The step fails when bump-minimum-dependencies exits with an error.

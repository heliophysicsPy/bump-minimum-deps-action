The purpose of this repository is to provide a GitHub Action to run [bump-minimum-dependencies](https://github.com/heliophysicsPy/bump-minimum-dependencies): a CLI tool that bumps the minimum allowed versions of core project dependencies, extras, and dependency groups.
Run `uvx bump-minimum-dependencies@latest --help` to get the CLI options of the latest release, and add `--dry-run` to a real command to print the `uv add` commands without changing `pyproject.toml`.
The recommended way to run `bump-minimum-dependencies` for a project is to include a configuration section in a project's `pyproject.toml`.

Command line options override the `[tool.bump-minimum-dependencies]` table, so an action input must be passed to the CLI only when the workflow sets it.
An input with a default that is always passed would silently override the project's configuration.
The exceptions are `drop-months` and `cooldown-months` set in the table for specific groups or extras, which override the command line.

`--pyproject-file`, `--dry-run` and `--lock` can't be set in the table, so a workflow can use them only if the action has inputs for them.
Keep `--lock` off by default, because `uv lock` can run code from the target repository.

The configuration table requires `bump-minimum-dependencies` 0.6.0 or later; earlier versions ignore it.
Version 0.6.0 also renamed `--skip-core` to `--no-core`, and made failures give nonzero exit codes, which are listed in the CLI's README.
The CLI needs Python 3.13 or later to run, whatever the target project's `requires-python`.

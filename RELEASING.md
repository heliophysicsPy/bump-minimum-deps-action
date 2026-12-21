# Releasing

1. If bump-minimum-dependencies has a new release, update the default of the `version` input in `action.yml` and `README.md`, and check whether new CLI options need inputs (see `AGENTS.md`). Dependabot doesn't track this version.
2. Make sure the Test and Lint workflows pass on `main`.
3. Create a GitHub release with a new tag `vX.Y.Z` on `main`, and select "Publish this Action to the GitHub Marketplace".
4. Move the major version tag to the release:

   ```sh
   git tag -f v1 vX.Y.Z
   git push -f origin v1
   ```

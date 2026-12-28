# Refreshing BiS guide data

The generated addon dataset lives in `ForeverBetterBiSLists/Data.lua`. It is built from the Wowhead Forever class guides by `tools/build_data.py`; do not edit the generated file manually.

## Automatic refresh

The GitHub Actions workflow `Refresh BiS Data` runs every Monday at 07:15 UTC. It can also be started manually from the Actions tab:

1. Select **Refresh BiS Data**.
2. Select **Run workflow** on the `master` branch.
3. Leave **Force metadata refresh** disabled for a normal refresh.

The workflow downloads the current guide pages, regenerates `Data.lua`, runs the parser unit tests and generated-data validator, and checks Lua syntax. If the generated dataset differs from `master`, it pushes the result to the dedicated `automation/refresh-bis-data` branch and creates a pull request. Later runs update that same open pull request instead of creating duplicates.

If the generated dataset is unchanged, no pull request is created. If an existing refresh pull request no longer contains any changes relative to `master`, the workflow closes it.

## Force metadata refresh

Enable **Force metadata refresh** when starting the workflow manually to ignore cached tooltip metadata and query every referenced entity again. This is slower and should be used when item names, quality, icons, item levels, reputation requirements or drop information appear stale.

Normal runs use a cache with a 30-day freshness window. Failed lookups are not treated as successful cache entries, and requests retry transient HTTP and connection failures.

## Review before merging

The generated-data validator checks:

- All 9 classes and 29 configured builds are present.
- Slot and ranked-row structures are valid.
- Every referenced item has metadata.
- Item and source faction markers are valid.
- Turn-in outputs refer to known item metadata.
- Dataset totals have not fallen below regression thresholds.

The parser regression suite runs offline and does not contact Wowhead. The refresh workflow runs these tests before opening the pull request and validates the newly generated data before pushing it.

Review changes to item rankings, sources, faction restrictions, guide dates and phase assignments before merging. Releases package the committed `Data.lua` snapshot; the publish workflow does not scrape Wowhead.

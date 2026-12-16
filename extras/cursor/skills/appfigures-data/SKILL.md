---
name: appfigures-data
description: Query Appfigures app revenue, downloads, metadata, and available data using npx @appfigures/cli. Use when the user asks for Appfigures data, app revenue, download estimates, app lists, market estimates, or available metrics for one or more apps.
disable-model-invocation: true
---

# Appfigures Data

Use `npx @appfigures/cli` to retrieve app metadata, available data, downloads, revenue, and market estimates from Appfigures. Assume the CLI is already authenticated unless an auth error appears.

## Defaults

- Use `npx @appfigures/cli` directly; do not require a global `af` install.
- Ask for missing app identifiers when needed: Appfigures accepts product IDs for individual storefront apps and unified app IDs for cross-store app records.
- Distinguish private account data from estimates:
  - Private owned/shared data: `sales.combined_downloads`, `sales.combined_revenue`
  - Market estimates or tracked competitors: `estimates.sales`, `estimates.revenue`
- Use explicit dates when the user gives a time range. Without dates, `metrics query` defaults to the last 30 days.

## Workflow

1. Identify the app or app list.
   - If the user gives app names, search first:
     ```sh
     npx @appfigures/cli apps search "APP NAME" --all-stores
     ```
   - If the user means their tracked apps:
     ```sh
     npx @appfigures/cli apps tracked --filter-apps-by-source=own,shared
     ```
   - If the user means tracked competitors:
     ```sh
     npx @appfigures/cli apps tracked --filter-apps-by-source=manual
     ```

2. Check available app data before querying private metrics:
   ```sh
   npx @appfigures/cli apps get APP_OR_UNIFIED_APP_ID
   ```
   Use this to confirm metadata and whether the account has access to data for that app.

3. Query downloads and revenue.
   - Single app, estimated downloads:
     ```sh
     npx @appfigures/cli metrics query estimates.sales --filter-apps-by-id=APP_OR_UNIFIED_APP_ID --group-by=date --granularity=monthly --start=YYYY-MM-DD --end=YYYY-MM-DD
     ```
   - Single app, estimated revenue:
     ```sh
     npx @appfigures/cli metrics query estimates.revenue --filter-apps-by-id=APP_OR_UNIFIED_APP_ID --group-by=date --granularity=monthly --start=YYYY-MM-DD --end=YYYY-MM-DD
     ```
   - Owned/shared app downloads:
     ```sh
     npx @appfigures/cli metrics query sales.combined_downloads --filter-apps-by-id=APP_OR_UNIFIED_APP_ID --group-by=date --granularity=monthly --start=YYYY-MM-DD --end=YYYY-MM-DD
     ```
   - Owned/shared app revenue:
     ```sh
     npx @appfigures/cli metrics query sales.combined_revenue --filter-apps-by-id=APP_OR_UNIFIED_APP_ID --group-by=date --granularity=monthly --start=YYYY-MM-DD --end=YYYY-MM-DD
     ```

4. For app lists, pass multiple IDs and group by product:
   ```sh
   npx @appfigures/cli metrics query estimates.revenue --filter-apps-by-id=APP_ID_1,APP_ID_2,APP_ID_3 --group-by=product --start=YYYY-MM-DD --end=YYYY-MM-DD
   ```
   ```sh
   npx @appfigures/cli metrics query estimates.sales --filter-apps-by-id=APP_ID_1,APP_ID_2,APP_ID_3 --group-by=product --start=YYYY-MM-DD --end=YYYY-MM-DD
   ```

5. For time-series comparisons across an app list, group by product and date:
   ```sh
   npx @appfigures/cli metrics query estimates.revenue --filter-apps-by-id=APP_ID_1,APP_ID_2,APP_ID_3 --group-by=product,date --granularity=monthly --start=YYYY-MM-DD --end=YYYY-MM-DD
   ```

## Useful Dimensions

- `--group-by=product` compares apps.
- `--group-by=date --granularity=daily|monthly` returns a time series.
- `--group-by=country` breaks data down by country.
- `--group-by=storefront` splits Apple, Google Play, and other storefronts.
- `--countries=US,GB,JP` limits the country set.
- `--count=N` limits rows or top products when grouping.
- `--all-time` requests all available history and is mutually exclusive with `--start` and `--end`.

## Available Fields and Metrics

When a query needs fields or datasets not covered here, inspect Appfigures docs from the CLI:

```sh
npx @appfigures/cli docs get numeric_metrics
```

```sh
npx @appfigures/cli explorer describe-fields
```

```sh
npx @appfigures/cli docs get catalog_playbook
```

Use `explorer list-products` when the user asks for available catalog data beyond time-series metrics:

```sh
npx @appfigures/cli explorer list-products --query='["match","product_id",APP_PRODUCT_ID]' --extra-fields=developer,storefronts,all_rating
```

## Reporting Back

Summarize results in plain language:

- State whether values are private account data or Appfigures estimates.
- Include the date range, countries, storefronts, and grouping used.
- Call out missing access, missing data, or stale/default assumptions.
- If the user asked for an app list, include a compact table with app, downloads, revenue, and notable available data.

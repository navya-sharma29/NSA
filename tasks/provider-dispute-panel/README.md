# Provider-Dispute Panel

## Objective

Construct a provider-dispute-level dataset using the Federal
Independent Dispute Resolution (IDR) Public Use Files to examine
provider participation, dispute outcomes, and bids and awards
relative to the Qualifying Payment Amount (QPA).

## Data

The panel covers 2023 Q1 through 2025 Q4 and includes:

- Out-of-Network Emergency and Non-Emergency Services
- Out-of-Network Air Ambulance Services

The 2022 files currently available for this task contain aggregate
reports rather than the dispute-level records required for panel
construction. Consequently, 2022 is not included in the current panel.

## Methodology

- Import and harmonize quarterly datasets through a common loop.
- Save intermediate checkpoints to avoid repeated raw data imports.
- Validate dispute and dispute line item identifiers.
- Resolve repeated reporting of dispute line items by retaining
  the most recent observation.
- Recover missing provider NPIs from other reports when possible.
- Assign dispute-specific synthetic identifiers when a usable NPI
  cannot be recovered.
- Distinguish synthetic identifiers from reported-format NPIs.
- Record reporting quarters and initiation dates where available.
- Construct provider-dispute-level measures of line item counts,
  dispute outcomes, provider and insurer bids, prevailing offers,
  and IDRE compensation.
- Express provider bids, insurer bids, and prevailing offers
  relative to the QPA.
- Exclude component items from bid, award, and winner calculations
  to avoid double counting bundled services.
- Flag negative QPA ratios and exclude affected ratios from
  aggregation.

## Output Files

The build and analysis scripts generate outputs in the `revised/`
subdirectory.

| File | Description |
|---|---|
| `provider-dispute-panel.dta` | Provider-dispute-level dataset |
| `summary-statistics.csv` | Overall panel and outcome statistics |
| `quarterly-statistics.csv` | Quarterly dispute and provider counts |
| `provider-activity.csv` | Distribution of provider activity across quarters |
| `build.log` | Build execution and validation results |
| `analysis.log` | Analysis execution and validation results |

Summary statistics are generated automatically by `analysis.do`
rather than manually entered into this README.

## Interpretation and Limitations

Synthetic identifiers represent individual disputes with missing
provider identifiers and should not be interpreted as distinct
actual providers.

Reported bid and award ratios exhibit substantial right skewness.
Extreme positive values are retained, including values verified
against the original CMS public use files.

The automated summary statistics include line-item-weighted means
and dispute-level means, medians, percentiles, and maximum values
to characterize these distributions.

Aggregated award-to-QPA ratios represent normalized payment measures,
not actual dollar payment shares.

Aggregate IDRE compensation should be interpreted cautiously
until its reporting unit and aggregation assumptions are verified.

Initiation dates are unavailable in some reporting quarters.
Reporting quarters should not be interpreted as initiation quarters.

## Reproduction

Run `run.do` from the task's `code/` directory.

Alternatively, run `build.do` followed by `analysis.do`.

If the revised panel has already been constructed, `analysis.do`
can be run independently to regenerate the summary tables.

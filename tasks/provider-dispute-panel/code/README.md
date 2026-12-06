# 2024–2025 Federal IDR Provider-Dispute Panel

## Objective

Construct a provider-dispute-level panel using the 2024 and 2025 Federal Independent Dispute Resolution (IDR) Public Use Files to track providers across disputes and reporting quarters.

## Data

The analysis uses all eight reporting quarters from 2024 and 2025, including:

- OON Emergency and Non-Emergency
- OON Air Ambulance

The original combined dataset contains 7,992,960 dispute line-item observations.

## Methodology

- Import and standardize quarterly datasets.
- Append the datasets and construct reporting-quarter and dispute initiation date variables.
- Use the 10-digit Provider/Facility NPI as a consistent provider identifier.
- Exclude missing or incorrectly formatted NPIs from the trackable panel.
- Aggregate line items to the provider-dispute-quarter level.
- Retain the latest reporting observation for each provider-dispute combination while recording its first and last reporting quarters.
- Validate the uniqueness of provider-dispute identifiers.

## Code

- `build.do`: Imports, processes, combines and constructs the panel datasets.
- `analysis.do`: Validates the datasets and generates summary statistics.
- `run.do`: Executes the build and analysis files.

To reproduce the analysis, navigate to the task's `code` directory in Stata and execute `do run.do`.

## Output

- `combined-line-items.dta`: Combined line-item-level dataset.
- `provider-dispute-quarter.dta`: One observation per provider-dispute-quarter combination.
- `provider-dispute-panel.dta`: One observation per provider-dispute combination.

## Results

| Statistic | Count |
|---|---:|
| Original line items | 7,992,960 |
| Provider-dispute observations | 3,028,840 |
| Provider-dispute-quarter observations | 3,031,696 |
| Unique provider NPIs | 19,519 |
| Unique provider-quarter combinations | 67,329 |
| Providers appearing in multiple quarters | 13,665 |
| Providers appearing in all eight quarters | 1,757 |
| Provider-dispute combinations spanning multiple quarters | 2,853 |
| Observations with initiation dates | 1,051,278 |

## Limitations

- 847,770 line-item observations (10.61%) are excluded from the trackable panel due to missing or incorrectly formatted NPIs.
- NPI validity is determined by format rather than verification against an official registry.
- Dispute initiation dates are not available for all observations.
- Reporting quarters do not necessarily represent dispute initiation quarters.
- Retained provider names, insurer names and payment outcomes have not been validated for consistency within disputes.
- The QPA and Offers tables are not included.
- Raw and generated datasets are excluded from version control.


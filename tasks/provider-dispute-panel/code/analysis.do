clear all
set more off

use "../output/provider-dispute-panel.dta", clear

* Validate final panel

isid provider_id disputenumber

assert valid_npi == 1
assert ~missing(provider_id)
assert ~missing(disputenumber)

* Summary statistics

describe

count

egen provider_tag = tag(provider_id)

count if provider_tag == 1

egen dispute_tag = tag(disputenumber)

count if dispute_tag == 1

tab year quarter

summarize n_dli n_reporting_quarters

count if n_reporting_quarters > 1

count if !missing(initiation_date)

* Provider activity across quarters

use "../output/provider-dispute-quarter.dta", clear

isid provider_id disputenumber reporting_quarter

egen provider_quarter_tag = tag(provider_id reporting_quarter)

bysort provider_id: egen active_quarters = total(provider_quarter_tag)

egen provider_tag = tag(provider_id)

tab active_quarters if provider_tag == 1

tab reporting_quarter if provider_quarter_tag == 1

clear all
set more off

capture log close panelanalysis
log using "../output/revised/analysis.log", text replace name(panelanalysis)

use "../output/revised/provider-dispute-panel.dta", clear

isid provider_id disputenumber
assert !missing(provider_id) & !missing(disputenumber)
assert provider_id == "SYN_" + disputenumber if synthetic_npi
assert regexm(provider_id, "^[0-9]+$") & strlen(provider_id) == 10 if !synthetic_npi

bysort provider_id: gen byte provider_tag = (_n == 1)

tempname summary qdis qids
tempfile summary_data qdis_data qids_data

postfile `summary' str60 statistic double value using `summary_data', replace

quietly count
post `summary' ("Provider-dispute observations") (r(N))

quietly count if provider_tag & !synthetic_npi
post `summary' ("Distinct reported-format NPIs") (r(N))

quietly count if provider_tag & synthetic_npi
post `summary' ("Synthetic provider identifiers") (r(N))

quietly count if synthetic_npi
post `summary' ("Disputes with synthetic provider identifiers") (r(N))

quietly count if recovered_any
post `summary' ("Disputes with an NPI recovered from another report") (r(N))

quietly count if n_reporting_quarters > 1
post `summary' ("Disputes appearing in multiple reporting quarters") (r(N))

quietly count if !missing(initiation_date)
post `summary' ("Disputes with reported initiation dates") (r(N))

quietly summarize n_dli, meanonly
post `summary' ("Distinct line items") (r(sum))

quietly summarize n_provider_wins, meanonly
local wins = r(sum)
post `summary' ("Provider-won line items") (`wins')

quietly summarize n_issuer_wins, meanonly
post `summary' ("Issuer-won line items") (r(sum))

quietly summarize n_decided, meanonly
local decided = r(sum)
post `summary' ("Line items with identifiable winners") (`decided')
post `summary' ("Overall line-item provider win rate") (cond(`decided'>0, `wins'/`decided', .))

foreach pair in provider_bid issuer_bid award {

    if "`pair'" == "provider_bid" {
        local count n_provider_bids
    }
    else if "`pair'" == "issuer_bid" {
        local count n_issuer_bids
    }
    else {
        local count n_award_values
    }

    quietly summarize `count', meanonly
    local denominator = r(sum)
    post `summary' ("Line items with `pair'/QPA reported") (`denominator')

    gen double weighted_ratio = mean_`pair'_qpa * `count'

    quietly summarize weighted_ratio, meanonly
    local numerator = r(sum)

    post `summary' ("Line-item mean `pair'/QPA") (cond(`denominator'>0, `numerator'/`denominator', .))

    drop weighted_ratio
}

quietly summarize n_decided_awards, meanonly
local reported_awards = r(sum)
post `summary' ("Decided line items with award/QPA reported") (`reported_awards')

quietly summarize sum_award_qpa, meanonly
local award_sum = r(sum)

quietly summarize sum_provider_won_qpa, meanonly
local provider_award_sum = r(sum)

post `summary' ("Provider-win share of summed award/QPA ratios") (cond(`award_sum'>0 & `reported_awards'>0, `provider_award_sum'/`award_sum', .))

quietly summarize idre_compensation, meanonly
local fee_n = r(N)
local fee_mean = r(mean)
local fee_sum = r(sum)

post `summary' ("Disputes with reported IDRE compensation") (`fee_n')
post `summary' ("Mean reported IDRE compensation (USD)") (`fee_mean')
post `summary' ("Total reported IDRE compensation (USD)") (cond(`fee_n'>0, `fee_sum', .))

foreach pair in provider_bid issuer_bid award {

    quietly summarize mean_`pair'_qpa, detail

    local n = r(N)
    local avg = r(mean)
    local p25 = r(p25)
    local med = r(p50)
    local p75 = r(p75)
    local p95 = r(p95)
    local p99 = r(p99)
    local max = r(max)

    post `summary' ("Disputes with `pair'/QPA reported") (`n')
    post `summary' ("Dispute-level mean `pair'/QPA") (`avg')
    post `summary' ("Dispute-level median `pair'/QPA") (`med')
    post `summary' ("Dispute-level p25 `pair'/QPA") (`p25')
    post `summary' ("Dispute-level p75 `pair'/QPA") (`p75')
    post `summary' ("Dispute-level p95 `pair'/QPA") (`p95')
    post `summary' ("Dispute-level p99 `pair'/QPA") (`p99')
    post `summary' ("Dispute-level maximum `pair'/QPA") (`max')
}

quietly count if mean_award_qpa > 10000 & !missing(mean_award_qpa)

post `summary' ("Disputes with mean award/QPA above 10000") (r(N))

postclose `summary'

postfile `qdis' int year byte quarter long disputes_reported disputes_latest using `qdis_data', replace

forvalues y = 2023/2025 {
    forvalues q = 1/4 {

        quietly count if observed_`y'q`q' == 1
        local appearances = r(N)

        quietly count if reporting_quarter == yq(`y',`q')

        post `qdis' (`y') (`q') (`appearances') (r(N))
    }
}

postclose `qdis'

keep provider_id synthetic_npi observed_*

collapse (max) observed_*, by(provider_id synthetic_npi)

isid provider_id

postfile `qids' int year byte quarter long reported_format_npis synthetic_ids using `qids_data', replace

forvalues y = 2023/2025 {
    forvalues q = 1/4 {

        quietly count if observed_`y'q`q' == 1 & !synthetic_npi
        local actual = r(N)

        quietly count if observed_`y'q`q' == 1 & synthetic_npi

        post `qids' (`y') (`q') (`actual') (r(N))
    }
}

postclose `qids'

egen byte active_quarters = rowtotal(observed_*)

assert inrange(active_quarters, 1, 12)

contract synthetic_npi active_quarters, freq(n_provider_ids)

sort synthetic_npi active_quarters

export delimited using "../output/revised/provider-activity.csv", replace

use `qdis_data', clear

merge 1:1 year quarter using `qids_data', assert(match) nogen

sort year quarter

export delimited using "../output/revised/quarterly-statistics.csv", replace

use `summary_data', clear

format value %21.8g

export delimited using "../output/revised/summary-statistics.csv", replace

display "Automated summary tables completed."

log close panelanalysis


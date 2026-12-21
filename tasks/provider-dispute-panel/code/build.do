clear all
set more off

local rebuild 0

capture mkdir "../output/revised"
capture mkdir "../output/revised/checkpoints"

capture log close panelbuild
log using "../output/revised/build.log", text replace name(panelbuild)

local files ""
local first ""

forvalues y = 2023/2025 {
    forvalues q = 1/4 {
        foreach type in emergency ambulance {

            local checkpoint "../output/revised/checkpoints/`y'q`q'-`type'.dta"

            if "`first'" == "" {
                local first "`checkpoint'"
            }
            else {
                local files "`files' `checkpoint'"
            }

            capture confirm file "`checkpoint'"
            if _rc == 0 & `rebuild' == 0 {
                display "Using saved checkpoint: `y' Q`q' `type'"
                continue
            }

            display "Importing: `y' Q`q' `type'"

            if "`type'" == "emergency" {
                local sheet "OON Emergency and Non-Emergency"
                local category "OON Emergency & Non-Emergency"
                local suffix "oon-emergency-&-non-emergency"
            }
            else {
                local sheet "OON Air Ambulance"
                local category "OON Air Ambulance"
                local suffix "oon-air-ambulance"
                if `y' == 2023 & `q' == 2 {
                    local sheet "Air Ambulance"
                }
            }

            if `y' == 2023 {
                if `q' == 1 {
                    local file "2023-q1-federal-idr-puf_0.xlsx"
                }
                else if `q' == 2 {
                    local file "Federal-IDR-PUF-for-2023-Q2.xlsx"
                }
                else {
                    local file "Federal IDR PUF for 2023 Q`q'.xlsx"
                }
            }
            else if `y' == 2024 {
                if `q' <= 2 {
                    local date "march-18-2025"
                }
                else {
                    local date "may-28-2025"
                }
                local file "federal-idr-puf-for-2024-q`q'-as-of-`date'.xlsx"
            }
            else {
                if `q' <= 2 {
                    local file "Federal IDR PUF for 2025 Q`q' - `category' (As of January 21, 2026).csv"
                }
                else {
                    local file "federal-idr-puf-2025-q`q'-`suffix'.csv"
                }
            }

            if `y' < 2025 {
                import excel using "../../../data/`y'/`file'", sheet("`sheet'") firstrow case(lower) allstring clear
            }
            else {
                import delimited using "../../../data/`y'/Q`q'/`file'", clear varnames(1) stringcols(_all)
            }

            local provider ""
local issuer ""
local award ""
local winner ""

foreach v of varlist _all {
    local lbl : variable label `v'
    local header = lower(trim("`lbl'"))

    if inlist("`header'", "provider/facility offer as % of qpa", "provider/facility offer as percent of qpa") {
        local provider "`provider' `v'"
    }

    if inlist("`header'", "health plan/issuer offer as % of qpa", "health plan/issuer offer as percent of qpa") {
        local issuer "`issuer' `v'"
    }

    if inlist("`header'", "prevailing party offer as % of qpa", "prevailing party offer as percent of qpa") {
        local award "`award' `v'"
    }

    if "`header'" == "offer selected from provider or issuer" {
        local winner "`winner' `v'"
    }
}

foreach k in provider issuer award winner {
    local matches : word count ``k''
    assert `matches' == 1
}

rename `provider' provider_bid_raw
rename `issuer' issuer_bid_raw
rename `award' award_raw
rename `winner' offer_winner

            capture confirm variable dateofinitiation
            if _rc != 0 {
                gen str10 dateofinitiation = ""
            }

            capture confirm variable initiatingparty
            if _rc != 0 {
                gen str30 initiatingparty = ""
            }

            keep disputenumber dlinumber providerfacilitynpinumber providerfacilityname healthplanissuername paymentdeterminationoutcome defaultdecision initiatingparty dateofinitiation disputelineitemtype offer_winner provider_bid_raw issuer_bid_raw award_raw idrecompensation

            foreach v in disputenumber dlinumber providerfacilitynpinumber providerfacilityname healthplanissuername paymentdeterminationoutcome defaultdecision initiatingparty disputelineitemtype offer_winner dateofinitiation {
                replace `v' = trim(`v')
            }

            assert !missing(disputenumber)
            assert !missing(dlinumber)
            isid disputenumber dlinumber

            gen int year = `y'
            gen byte quarter = `q'
            gen str9 source = "`type'"
            gen int reporting_quarter = yq(year, quarter)
            format reporting_quarter %tq

            gen double initiation_date = daily(dateofinitiation, "YMD")
            replace initiation_date = daily(dateofinitiation, "MDY") if missing(initiation_date)
            format initiation_date %td

            assert !missing(initiation_date) | inlist(lower(dateofinitiation), "", "nr", "n/r", "n/a", "na", ".", "unknown", "unreported", "not reported")
            drop dateofinitiation

            gen byte valid_npi = regexm(providerfacilitynpinumber, "^[0-9]+$") & strlen(providerfacilitynpinumber) == 10

            gen str18 npi_status = "reported_format" if valid_npi
            replace npi_status = "not_reported" if !valid_npi & inlist(lower(providerfacilitynpinumber), "", "nr", "n/r", "n/a", "na", "unknown", "redacted", "unreported", "not reported")
            replace npi_status = "malformed_numeric" if !valid_npi & missing(npi_status) & regexm(providerfacilitynpinumber, "^[0-9]+$")
            replace npi_status = "other_malformed" if !valid_npi & missing(npi_status)
            assert !missing(npi_status)

            list provider_bid_raw issuer_bid_raw award_raw in 1/3, noobs

            foreach v in provider_bid issuer_bid award {
                gen double `v'_qpa = real(subinstr(subinstr(trim(`v'_raw), ",", "", .), "%", "", .))
                replace `v'_qpa = `v'_qpa / 100 if strpos(`v'_raw, "%") > 0

                capture assert !missing(`v'_qpa) | inlist(lower(trim(`v'_raw)), "", ".", "nr", "n/r", "n/a", "na", "+", "-", "unknown") | inlist(lower(trim(`v'_raw)), "unreported", "not reported", "redacted")

                if _rc != 0 {
                    preserve
                    keep if missing(`v'_qpa) & !inlist(lower(trim(`v'_raw)), "", ".", "nr", "n/r", "n/a", "na", "+", "-", "unknown") & !inlist(lower(trim(`v'_raw)), "unreported", "not reported", "redacted")
                    contract `v'_raw
                    export delimited using "../output/revised/unexpected-`v'-`y'q`q'-`type'.csv", replace
                    restore
                    display as error "Unexpected `v' values: inspect diagnostic CSV"
                    error 9
                }

                            }

            gen byte negative_qpa = provider_bid_qpa < 0 | issuer_bid_qpa < 0 | award_qpa < 0

            quietly count if negative_qpa == 1

            if r(N) > 0 {
                preserve
                keep if negative_qpa == 1
                keep year quarter source disputenumber dlinumber provider_bid_raw issuer_bid_raw award_raw
                export delimited using "../output/revised/negative-qpa-`y'q`q'-`type'.csv", replace
                restore
            }

            foreach v in provider_bid issuer_bid award {
                replace `v'_qpa = . if negative_qpa == 1
                assert `v'_qpa >= 0 if !missing(`v'_qpa)
                drop `v'_raw
            }

            gen double idre_compensation = real(subinstr(subinstr(trim(idrecompensation), char(36), "", .), ",", "", .))
            assert !missing(idre_compensation) | inlist(lower(trim(idrecompensation)), "", ".", "nr", "n/r", "n/a", "na", "+", "-", "unknown") | inlist(lower(trim(idrecompensation)), "unreported", "not reported", "redacted")
            assert idre_compensation >= 0 if !missing(idre_compensation)
            drop idrecompensation

            replace offer_winner = lower(offer_winner)
            replace disputelineitemtype = lower(disputelineitemtype)

            gen byte component = strpos(disputelineitemtype, "component") > 0
            gen byte provider_win = strpos(offer_winner, "in favor of provider") == 1
            gen byte issuer_win = strpos(offer_winner, "in favor of plan") == 1

            assert provider_win + issuer_win <= 1
            assert provider_win | issuer_win | inlist(offer_winner, "", ".", "nr", "n/r", "n/a", "na", "unknown", "unreported", "not reported") | inlist(offer_winner, "redacted", "-")
            quietly count if component == 1 & (provider_win == 1 | issuer_win == 1)

if r(N) > 0 {
    preserve
    keep if component == 1 & (provider_win == 1 | issuer_win == 1)
    keep year quarter source disputenumber dlinumber offer_winner disputelineitemtype
    export delimited using "../output/revised/component-winners-`y'q`q'-`type'.csv", replace
    restore
}

replace provider_win = 0 if component == 1
replace issuer_win = 0 if component == 1

assert !component | (provider_win == 0 & issuer_win == 0)

            gen byte decided = provider_win + issuer_win

            foreach v in provider_bid_qpa issuer_bid_qpa award_qpa {
                replace `v' = . if component
            }

            drop offer_winner disputelineitemtype
            compress
            save "`checkpoint'", replace
            display "Saved checkpoint: `y' Q`q' `type'"
        }
    }
}

use "`first'", clear
append using `files'

isid disputenumber dlinumber reporting_quarter
assert inrange(reporting_quarter, yq(2023,1), yq(2025,4))

forvalues y = 2023/2025 {
    forvalues q = 1/4 {
        quietly count if year == `y' & quarter == `q' & source == "emergency"
        assert r(N) > 0
        quietly count if year == `y' & quarter == `q' & source == "ambulance"
        assert r(N) > 0
    }
}

preserve
keep year quarter source npi_status
contract year quarter source npi_status, freq(n_reported_lines)
export delimited using "../output/revised/npi-diagnostics.csv", replace
restore

preserve
keep if !valid_npi
keep providerfacilitynpinumber npi_status
contract providerfacilitynpinumber npi_status, freq(n_reported_lines)
gsort -n_reported_lines
export delimited using "../output/revised/invalid-npi-values.csv", replace
restore

rename providerfacilitynpinumber provider_id

bysort disputenumber (valid_npi provider_id): gen str10 known_npi = provider_id[_N] if valid_npi[_N] == 1

capture assert provider_id == known_npi if valid_npi

if _rc != 0 {
    preserve
    keep if valid_npi & provider_id != known_npi
    keep disputenumber provider_id known_npi reporting_quarter
    duplicates drop
    export delimited using "../output/revised/conflicting-npis.csv", replace
    restore
    display as error "More than one reported NPI for a dispute; review conflicting-npis.csv"
    error 9
}

gen byte recovered_npi = !valid_npi & !missing(known_npi)
replace provider_id = known_npi if recovered_npi
gen byte synthetic_npi = !valid_npi & missing(known_npi)

replace provider_id = "" if synthetic_npi
recast str32 provider_id
assert strlen(disputenumber) <= 28
replace provider_id = "SYN_" + disputenumber if synthetic_npi

assert !missing(provider_id)
assert regexm(provider_id, "^[0-9]+$") & strlen(provider_id) == 10 if !synthetic_npi
assert provider_id == "SYN_" + disputenumber if synthetic_npi
assert recovered_npi == 0 if synthetic_npi

preserve
keep year quarter valid_npi recovered_npi synthetic_npi
contract year quarter valid_npi recovered_npi synthetic_npi, freq(n_reported_lines)
export delimited using "../output/revised/npi-resolution.csv", replace
restore

bysort disputenumber: egen byte recovered_any = max(recovered_npi)

drop known_npi valid_npi npi_status recovered_npi

replace defaultdecision = "" if inlist(lower(trim(defaultdecision)), "n/a", "nr", "n/r", "na")

tempfile metadata

preserve

keep provider_id disputenumber reporting_quarter providerfacilityname healthplanissuername paymentdeterminationoutcome defaultdecision initiatingparty initiation_date idre_compensation source synthetic_npi recovered_any

sort provider_id disputenumber reporting_quarter

foreach v in providerfacilityname healthplanissuername paymentdeterminationoutcome defaultdecision initiatingparty initiation_date idre_compensation source synthetic_npi {
    display "Checking dispute-level attribute: `v'"
    by provider_id disputenumber reporting_quarter: assert `v' == `v'[1]
}

by provider_id disputenumber reporting_quarter: keep if _n == 1
isid provider_id disputenumber reporting_quarter

sort provider_id disputenumber reporting_quarter

by provider_id disputenumber: gen int first_quarter = reporting_quarter[1]
by provider_id disputenumber: gen int last_quarter = reporting_quarter[_N]
by provider_id disputenumber: gen byte n_reporting_quarters = _N
by provider_id disputenumber: gen long quarter_mask = sum(2^(reporting_quarter - yq(2023,1)))
by provider_id disputenumber: keep if _n == _N

format first_quarter last_quarter %tq

gen int year = year(dofq(reporting_quarter))
gen byte quarter = quarter(dofq(reporting_quarter))

forvalues y = 2023/2025 {
    forvalues q = 1/4 {
        local bit = yq(`y',`q') - yq(2023,1)
        gen byte observed_`y'q`q' = mod(floor(quarter_mask / 2^`bit'), 2)
    }
}

drop quarter_mask

isid provider_id disputenumber
compress
save `metadata', replace

restore

keep provider_id disputenumber dlinumber reporting_quarter provider_win issuer_win decided component provider_bid_qpa issuer_bid_qpa award_qpa

bysort disputenumber dlinumber (reporting_quarter): keep if _n == _N

isid disputenumber dlinumber
local distinct_lines = _N

gen byte one = 1
gen double decided_award_qpa = award_qpa if decided == 1
gen double provider_won_award_qpa = cond(provider_win == 1, award_qpa, 0) if decided == 1 & !missing(award_qpa)

collapse (sum) n_dli=one n_provider_wins=provider_win n_issuer_wins=issuer_win n_decided=decided n_components=component sum_award_qpa=decided_award_qpa sum_provider_won_qpa=provider_won_award_qpa ///
    (mean) mean_provider_bid_qpa=provider_bid_qpa mean_issuer_bid_qpa=issuer_bid_qpa mean_award_qpa=award_qpa ///
    (count) n_provider_bids=provider_bid_qpa n_issuer_bids=issuer_bid_qpa n_award_values=award_qpa n_decided_awards=decided_award_qpa, by(provider_id disputenumber)

quietly summarize n_dli, meanonly
assert r(sum) == `distinct_lines'

replace sum_award_qpa = . if n_decided_awards == 0
replace sum_provider_won_qpa = . if n_decided_awards == 0

gen double provider_win_rate = n_provider_wins / n_decided if n_decided > 0

gen double provider_qpa_scaled_share = sum_provider_won_qpa / sum_award_qpa if sum_award_qpa > 0 & !missing(sum_award_qpa)

isid provider_id disputenumber

merge 1:1 provider_id disputenumber using `metadata', assert(match) nogen

assert n_provider_wins + n_issuer_wins == n_decided
assert n_decided + n_components <= n_dli
assert n_provider_bids <= n_dli & n_issuer_bids <= n_dli & n_award_values <= n_dli
assert n_decided_awards <= n_decided

assert inrange(provider_win_rate, 0, 1) if !missing(provider_win_rate)
assert inrange(provider_qpa_scaled_share, 0, 1.00000001) if !missing(provider_qpa_scaled_share)

assert inrange(n_reporting_quarters, 1, 12)
assert first_quarter <= last_quarter

egen byte check_quarters = rowtotal(observed_*), missing
assert check_quarters == n_reporting_quarters
drop check_quarters

isid provider_id disputenumber
isid disputenumber

label variable provider_id "Reported-format NPI or synthetic dispute-specific ID"
label variable synthetic_npi "1 if no reported-format NPI could be recovered"
label variable recovered_any "1 if any report for dispute had NPI recovered"
label variable n_dli "Distinct line items across all reported quarters"
label variable provider_win_rate "Provider wins divided by decided line items"
label variable mean_provider_bid_qpa "Mean provider bid / QPA, reported eligible lines"
label variable mean_issuer_bid_qpa "Mean issuer bid / QPA, reported eligible lines"
label variable mean_award_qpa "Mean prevailing offer / QPA, reported eligible lines"
label variable sum_award_qpa "Sum of award/QPA ratios among decided lines with ratio"
label variable sum_provider_won_qpa "Sum of award/QPA ratios on provider-won decided lines"
label variable provider_qpa_scaled_share "Provider-win share of summed award/QPA ratios, not dollars"
label variable idre_compensation "IDRE compensation once per dispute, latest reporting quarter"
label variable reporting_quarter "Latest reporting quarter of dispute"

order provider_id disputenumber synthetic_npi recovered_any year quarter reporting_quarter first_quarter last_quarter n_reporting_quarters n_dli

compress

save "../output/revised/provider-dispute-panel.dta", replace

display "Revised 2023-2025 provider-dispute panel completed."

log close panelbuild


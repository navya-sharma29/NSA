clear all
set more off

* Import and process 2024 data

foreach q in 1 2 3 4 {

    if `q' <= 2 {
        local date "march-18-2025"
    }
    else {
        local date "may-28-2025"
    }

    foreach type in emergency ambulance {

        if "`type'" == "emergency" {
            local sheet "OON Emergency and Non-Emergency"
        }
        else {
            local sheet "OON Air Ambulance"
        }

        display "Processing 2024 Q`q' - `type'"

        import excel using "../../../data/2024/federal-idr-puf-for-2024-q`q'-as-of-`date'.xlsx", sheet("`sheet'") firstrow case(lower) allstring clear

        keep disputenumber dlinumber providerfacilitynpinumber providerfacilityname healthplanissuername paymentdeterminationoutcome

        gen year = 2024
        gen quarter = `q'
        gen source = "`type'"
        gen str10 dateofinitiation = ""

        compress

        save "../output/2024q`q'-`type'.dta", replace
    }
}

* Import and process 2025 data

foreach q in 1 2 3 4 {

    foreach type in emergency ambulance {

        if "`type'" == "emergency" {
            local category "OON Emergency & Non-Emergency"
            local suffix "oon-emergency-&-non-emergency"
        }
        else {
            local category "OON Air Ambulance"
            local suffix "oon-air-ambulance"
        }

        if `q' <= 2 {
            local file "Federal IDR PUF for 2025 Q`q' - `category' (As of January 21, 2026).csv"
        }
        else {
            local file "federal-idr-puf-2025-q`q'-`suffix'.csv"
        }

        display "Processing 2025 Q`q' - `type'"

        import delimited using "../../../data/2025/Q`q'/`file'", clear varnames(1) stringcols(_all)

        capture confirm variable dateofinitiation
        if _rc != 0 {
            gen str10 dateofinitiation = ""
        }

        keep disputenumber dlinumber providerfacilitynpinumber providerfacilityname healthplanissuername paymentdeterminationoutcome dateofinitiation

        gen year = 2025
        gen quarter = `q'
        gen source = "`type'"

        compress

        save "../output/2025q`q'-`type'.dta", replace
    }
}

* Append processed datasets

use "../output/2024q1-emergency.dta", clear

foreach y in 2024 2025 {
    foreach q in 1 2 3 4 {
        foreach type in emergency ambulance {

            if !(`y' == 2024 & `q' == 1 & "`type'" == "emergency") {
                append using "../output/`y'q`q'-`type'.dta"
            }
        }
    }
}

* Construct identifiers and dates

replace providerfacilitynpinumber = trim(providerfacilitynpinumber)
replace disputenumber = trim(disputenumber)
replace dlinumber = trim(dlinumber)

gen valid_npi = regexm(providerfacilitynpinumber, "^[0-9]+$") & strlen(providerfacilitynpinumber) == 10

assert ~missing(disputenumber)
assert ~missing(dlinumber)

gen reporting_quarter = yq(year, quarter)
format reporting_quarter %tq

gen initiation_date = daily(dateofinitiation, "MDY")
replace initiation_date = daily(dateofinitiation, "YMD") if missing(initiation_date)
format initiation_date %td

compress

save "../output/combined-line-items.dta", replace

* Validate provider identifiers

count if valid_npi == 0

duplicates report providerfacilitynpinumber disputenumber

egen dispute_tag = tag(disputenumber)

bysort disputenumber: egen first_quarter = min(reporting_quarter)
bysort disputenumber: egen last_quarter = max(reporting_quarter)

count if first_quarter != last_quarter & dispute_tag == 1

tab year quarter

* Investigate invalid provider identifiers

tab providerfacilitynpinumber if valid_npi == 0, sort

tab year quarter if valid_npi == 0

bysort disputenumber: egen has_valid_npi = max(valid_npi)

count if valid_npi == 0 & has_valid_npi == 1

count if valid_npi == 0 & has_valid_npi == 0

* Construct provider identifiers

keep if valid_npi == 1

clonevar provider_id = providerfacilitynpinumber

drop dispute_tag first_quarter last_quarter has_valid_npi

* Validate dispute-level attributes

sort provider_id disputenumber reporting_quarter

foreach v in providerfacilityname healthplanissuername paymentdeterminationoutcome {

    by provider_id disputenumber reporting_quarter: assert `v' == `v'[1]
}

* Construct provider-dispute-quarter dataset

bysort provider_id disputenumber reporting_quarter dlinumber: gen byte dli_tag = (_n == 1)

by provider_id disputenumber reporting_quarter: gen long n_dli = sum(dli_tag)

by provider_id disputenumber reporting_quarter: replace n_dli = n_dli[_N]

by provider_id disputenumber reporting_quarter: keep if _n == 1

drop dli_tag dlinumber

isid provider_id disputenumber reporting_quarter

compress

save "../output/provider-dispute-quarter.dta", replace

* Construct final provider-dispute panel

bysort provider_id disputenumber (reporting_quarter): gen first_quarter = reporting_quarter[1]

by provider_id disputenumber: gen last_quarter = reporting_quarter[_N]

by provider_id disputenumber: gen n_reporting_quarters = _N

by provider_id disputenumber: keep if _n == _N

format first_quarter last_quarter %tq

isid provider_id disputenumber

assert valid_npi == 1
assert ~missing(provider_id)
assert ~missing(disputenumber)

compress

save "../output/provider-dispute-panel.dta", replace

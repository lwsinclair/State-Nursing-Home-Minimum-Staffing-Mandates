*******************************************************************************
**Housekeeping**

*SET PRIMARY DIRECTORY*
global dir "" 
cd "$dir"
global output "$dir/output"

*SET UP DATA ENVIRONMENT*
clear
set seed 123
set more off

*SET UP MODULES
capture ssc install reghdfe, replace
capture ssc install ftools, replace
capture ssc install ppmlhdfe, replace
capture ssc install parmest, replace
*******************************************************************************

// CHOOSE CONTROL GROUP
	loc both		            1
	loc new						0
	loc updated					0
	
// CHOOSE STRTIFIED SAMPLE
	loc pre_2020				0 
	loc post_2020				0 

// CHOOSE STRTIFIED SAMPLE - ALT
	loc wo_specific				0 
	loc w_specific				0 

// CHOOSE IF EXCLUDE PA
	loc exclude_pa				0

// CHOOSE IF EXCLUDE AZ
	loc exclude_az				0
	
// CHOOSE IF EXCLUDE CT/RI
	loc exclude_ctri			0


if `both' {
	cd "$output/ppmlhdfe plots/qtr level/both"

	if `exclude_az' {
		cd "$output/ppmlhdfe plots/qtr level/both/exclude_az"
	}
	
	if `exclude_ctri' {
		cd "$output/ppmlhdfe plots/qtr level/both/exclude_ctri"
	}

	if `pre_2020' {
		cd "$output/ppmlhdfe plots/qtr level/both/pre2020"
	}
	
	if `post_2020' {
		cd "$output/ppmlhdfe plots/qtr level/both/post2020"
	}

	if `wo_specific' {
		cd "$output/ppmlhdfe plots/qtr level/both/wo_specific"
	}
	
	if `w_specific' {
		cd "$output/ppmlhdfe plots/qtr level/both/w_specific"
	}
}

if `new' {
	cd "$output/ppmlhdfe plots/qtr level/new"
	
	if `pre_2020' {
		cd "$output/ppmlhdfe plots/qtr level/new/pre2020"
	}
	
	if `post_2020' {
		cd "$output/ppmlhdfe plots/qtr level/new/post2020"
	}
}

if `updated' {
	cd "$output/ppmlhdfe plots/qtr level/updated"
	
	if `pre_2020' {
		cd "$output/ppmlhdfe plots/qtr level/updated/pre2020"
	}
	
	if `post_2020' {
		cd "$output/ppmlhdfe plots/qtr level/updated/post2020"
	}
}


// READ ANALYTICAL DATA
use "$output\nh_staffing_qtr_lvl_new.dta", clear
tab STATE_CD if MANDATE_CATEGORY > 1, m

gen mandate_spec_grouping = .
	replace mandate_spec_grouping = 1 if inlist(STATE_CD, "AZ", "AR", "CT")
	replace mandate_spec_grouping = 2 if MANDATE_CATEGORY > 1 & mandate_spec_grouping == .

tab STATE_CD mandate_spec_grouping, m
tab MANDATE_CATEGORY mandate_spec_grouping, m

if `exclude_az' {
	drop if STATE_CD == "AZ"
	tab STATE_CD if MANDATE_CATEGORY > 1, m
}

if `exclude_ctri' {
	drop if STATE_CD == "CT" | STATE_CD == "RI"
	tab STATE_CD if MANDATE_CATEGORY > 1, m
}

if `wo_specific' {
	drop if mandate_spec_grouping == 2
	tab STATE_CD if MANDATE_CATEGORY > 1, m
}

if `w_specific' {
	drop if mandate_spec_grouping == 1
	tab STATE_CD if MANDATE_CATEGORY > 1, m
}

if `pre_2020' {
	drop if EFFECTIVE_YEAR_REAL >= 2020
	tab STATE_CD if MANDATE_CATEGORY > 1, m
}

if `post_2020' {
	drop if EFFECTIVE_YEAR_REAL < 2020
	tab STATE_CD if MANDATE_CATEGORY > 1, m
}

rename *, lower

* Keep the right control group
if `new' {
	drop if mandate_category == 3
}

if `updated' {
	drop if mandate_category == 2
}


* calculate number of nursing homes in 2010, by state
preserve 

tempfile baseline

keep if year == 2010 & qtr == 1
keep if closed_yr == 0

egen n_ccn_2010 = count(ccnnum), by(state_cd)

keep state_cd n_ccn_2010
duplicates drop

save `baseline'

restore


* count closure by state, year
preserve 

tempfile outcome

keep if termination_year_final ~= . 
keep ccnnum state_cd termination_qtr_since
duplicates drop 
rename termination_qtr_since qtr

egen count_closure = count(ccnnum), by(state_cd qtr)
keep state_cd qtr count_closure
duplicates drop

reshape wide count_closure, i(state_cd) j(qtr)

foreach var of varlist count_closure* {
	replace `var' = 0 if `var' == .
}

reshape long count_closure, i(state_cd) j(qtr)
sort state_cd qtr

save `outcome'

restore


* mandate exposure
preserve

tempfile exposure
keep state_cd effective_qtr_real mandate_category mandate mandate_after_2017
duplicates drop

save `exposure'

restore 


// model 

clear 
use `baseline'
expand 52
bys state_cd: gen qtr = _n + 4 

merge 1:1 state_cd qtr using `outcome', nogen 
merge m:1 state_cd using `exposure', nogen
rename state_cd, upper
merge m:1 STATE_CD using "$output/state_characteristics.dta", nogen keep(match)
rename *, lower

replace count_closure = 0 if count_closure == .

gen time_to_treat = qtr - effective_qtr_real
	replace time_to_treat = . if mandate_category == 1
	
egen n_ccn_2010_w = std(n_ccn_2010)
gen ln_n_ccn_2010 = log(n_ccn_2010)

tab time_to_treat, gen(tt_)


* binned endpoint
gen time_to_treat_binned = time_to_treat
	replace time_to_treat_binned = -9 if time_to_treat <= -9
	replace time_to_treat_binned = 8 if time_to_treat >= 8

tab time_to_treat_binned, gen(tt_binned_)

encode state_cd, gen(state_id)

save model_data, replace

//log using ppmlhdfe_log, text replace

//////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////
/// BINNED ENDPOINTS: "relative quarters <= -9" and "relative quarters >= +8"
//////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////

use model_data, replace 
xtset state_id qtr

* Estimate Poisson model with ppmlhdfe
ppmlhdfe count_closure ///
    tt_binned_1-tt_binned_8 tt_binned_10-tt_binned_18 [fw = n_ccn_2010], ///
    absorb(state_id qtr) vce(cluster state_id) d

* Estimate margins (AME Average Δ in count)
estpost margins, dydx(_all)

* Joint significance test (Wald Chi-sq test)
testparm tt_binned_1-tt_binned_8

* Save coefficients for plotting
parmest, norestore list(parm estimate stderr min95 max95) saving(poisson_event_plot, replace)

use poisson_event_plot, clear

* Keep only event-time dummies
keep if substr(parm, 1, 3) == "tt_"

* Generate event time
gen event_time = real(substr(parm, 11, .)) - 10

* Drop binned estimates before plotting
drop if event_time == -9 | event_time == 8

export excel event_time estimate min95 max95 p using etable_ppmlhdfe, replace

* Plot
twoway (rcap min95 max95 event_time) (scatter estimate event_time), ///
    yline(0, lpattern(dash)) ///
    xline(-1, lpattern(solid)) ///
    xtitle("Quarters to treatment") ///
    ytitle("Average marginal effect") ///
    xscale(range(-8, 7)) xlabel(-8(1)7) ///
    yscale(range(-3.5, 2.5)) ylabel(-3.5(0.5)2.5) ///
    title("Count of Closure (Poisson, ppmlhdfe), unadjusted") ///
    legend(off)

graph export "poisson_qtr_binned.png", width(3000) replace


use model_data, replace 
xtset state_id qtr

* Calcualte ATT
gen post = (qtr >= effective_qtr_real & mandate_category > 1)

/* estimate a simpler Poisson */
ppmlhdfe count_closure post [fw = n_ccn_2010], absorb(state_id qtr) vce(cluster state_id) d

margins, dydx(post) /* estimate of average marginal effect of treatment, which can be interpreted as an ATT*/
*For nonlinear models like Poisson, this is often called "average partial effect" rather than ATT strictly speaking, but it's close in spirit.


exit, clear




/* ADJUSTED */

use model_data, replace 
xtset state_id qtr

* Estimate Poisson model with ppmlhdfe
ppmlhdfe count_closure ///
    tt_binned_1-tt_binned_8 tt_binned_10-tt_binned_18 ///
	paymcaid paymcare occpct totbeds_num part_of_a_chain profit_yn hospital_based_ltc [fw = n_ccn_2010], ///
    absorb(qtr) vce(cluster state_id) d

* Estimate margins (AME Average Δ in count per unit X	count	Population-average marginal effect)
estpost margins, dydx(_all)

* Joint significance test (Wald Chi-sq test)
testparm tt_binned_1-tt_binned_8

* Save coefficients for plotting
parmest, norestore list(parm estimate stderr min95 max95) saving(poisson_event_plot, replace)

use poisson_event_plot, clear

* Keep only event-time dummies
keep if substr(parm, 1, 3) == "tt_"

* Generate event time (assuming tt_binned_# are like tt_binned_1...18)
gen event_time = real(substr(parm, 11, .)) - 10

* Drop binned estimates
drop if event_time == -9 | event_time == 8

* Plot
twoway (rcap min95 max95 event_time) (scatter estimate event_time), ///
    yline(0, lpattern(dash)) ///
    xline(-1, lpattern(solid)) ///
    xtitle("Quarters to treatment") ///
    ytitle("Average marginal effect") ///
    xscale(range(-8, 7)) xlabel(-8(1)7) ///
    yscale(range(-3.5, 2.5)) ylabel(-3.5(0.5)2.5) ///
    title("Count of Closure (Poisson, ppmlhdfe), adjusted") ///
    legend(off)

graph export "poisson_qtr_binned_adj.png", width(3000) replace

use model_data, replace 
xtset state_id qtr

* Calcualte ATT
gen post = (qtr >= effective_qtr_real & mandate_category > 1)

/* estimate a simpler Poisson */
ppmlhdfe count_closure post ///
	paymcaid paymcare occpct totbeds_num part_of_a_chain profit_yn hospital_based_ltc [fw = n_ccn_2010], absorb(qtr) vce(cluster state_id) d

margins, dydx(post) /* estimate of average marginal effect of treatment, which can be interpreted as an ATT*/
*For nonlinear models like Poisson, this is often called "average partial effect" rather than ATT strictly speaking, but it's close in spirit.

exit, clear

















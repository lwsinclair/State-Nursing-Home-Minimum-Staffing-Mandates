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
capture ssc install drdid, all replace
capture ssc install csdid, all replace
capture ssc install addplot, all replace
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
	cd "$output/CSDID/year level/both"

	if `exclude_az' {
		cd "$output/CSDID/year level/both/exclude_az"
	}
	
	if `exclude_ctri' {
		cd "$output/CSDID/year level/both/exclude_ctri"
	}

	if `pre_2020' {
		cd "$output/CSDID/year level/both/pre2020"
	}
	
	if `post_2020' {
		cd "$output/CSDID/year level/both/post2020"
	}


	if `wo_specific' {
		cd "$output/CSDID/year level/both/wo_specific"
	}
	
	if `w_specific' {
		cd "$output/CSDID/year level/both/w_specific"
	}
}

if `new' {
	cd "$output/CSDID/year level/new"

	if `pre_2020' {
		cd "$output/CSDID/year level/new/pre2020"
	}
	
	if `post_2020' {
		cd "$output/CSDID/year level/new/post2020"
	}
}

if `updated' {
	cd "$output/CSDID/year level/updated"

	if `pre_2020' {
		cd "$output/CSDID/year level/updated/pre2020"
	}
	
	if `post_2020' {
		cd "$output/CSDID/year level/updated/post2020"
	}
}


// READ ANALYTICAL DATA
use "$output\nh_staffing_yr_lvl_new.dta", clear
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

* Merge with baseline characteristics
merge m:1 CCNNUM using "$output/nh_denom_characteristics_updated.dta", keep(match)
drop _merge 

rename *, lower
encode state_cd, gen(state_id)

* Create first treat variable (for csdid package) 
gen first_treat = 0
	replace first_treat = effective_year_real if mandate_category > 1

* Keep the right control group
if `new' {
	drop if mandate_category == 3
}

if `updated' {
	drop if mandate_category == 2
}

eststo clear

**********************************************************************
* Outcome: Financial measures
**********************************************************************

gen time_to_treat = year - effective_year_real
    replace time_to_treat = . if mandate_category == 1

capture program drop event_finance
program define event_finance


quietly summarize time_to_treat
loc min_rel_time = r(min)
loc max_rel_time = r(max)
di `min_rel_time'
di `max_rel_time'

* UPDATE: CHANGE TO -5 - +3
* dealing with edge cases
loc event_min = max(-5, `min_rel_time')
loc event_max = min(3, `max_rel_time')
loc bin_left_max = max(-6, `min_rel_time')
loc bin_right_min = min(4, `max_rel_time')

* show final intrevals
di `min_rel_time'
di `bin_left_max'
di `event_min'
di `event_max'
di `bin_right_min'
di `max_rel_time'

//Unadjusted
csdid `1', ivar(ccnnum) time(year) gvar(first_treat) cluster(state_id)
estat cevent, window(`bin_right_min', `max_rel_time') esave(csdid_`1'_bin_right) replace
estat event, window(`event_min', `event_max') esave(csdid_`1'_bin_event) replace
csdid_plot, style(rspike) title("`3', unadjusted") xtitle("Years to Mandate")
capture estat cevent, window(`min_rel_time', `bin_left_max') esave(csdid_`1'_bin_left) replace
capture estat simple, esave(csdid_`2'_unadj_simple) replace
eststo: estimates use csdid_`2'_unadj_simple
addplot: , xscale(range(-5, 3)) xlabel(-5(1)3) yscale(range(`4', `6')) ylabel(`4'(`5')`6') legend(order(1 "Pre-Treatment" 3 "Post-Treatment"))
graph export "csdid_`2'_unadj_`i'.png", width(3000) replace

estimates use csdid_`1'_bin_event
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'.xlsx", replace)

estimates use csdid_`2'_unadj_simple
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'_unadj_ci.xlsx", replace)
etable, cstat(_r_b) cstat(_r_p, nformat(%9.5f)) export("etable_`1'_unadj_p.xlsx", replace)

//Adjusted
csdid `1' paymcaid paymcare occpct totbeds_num part_of_a_chain profit_yn hospital_based_ltc, ///
	ivar(ccnnum) time(year) gvar(first_treat) cluster(state_id) 
estat cevent, window(`bin_right_min', `max_rel_time') esave(csdid_`1'_bin_right) replace
estat event, window(`event_min', `event_max') esave(csdid_`1'_bin_event) replace
csdid_plot, style(rspike) title("`3', adjusted") xtitle("Years to Mandate")
capture estat cevent, window(`min_rel_time', `bin_left_max') esave(csdid_`1'_bin_left) replace
capture estat simple, esave(csdid_`2'_adj_simple) replace
eststo: estimates use csdid_`2'_adj_simple
addplot: , xscale(range(-5, 3)) xlabel(-5(1)3) yscale(range(`4', `6')) ylabel(`4'(`5')`6') legend(order(1 "Pre-Treatment" 3 "Post-Treatment"))
graph export "csdid_`2'_adj_`i'.png", width(3000) replace

estimates use csdid_`2'_adj_simple
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'_adj_ci.xlsx", replace)
etable, cstat(_r_b) cstat(_r_p, nformat(%9.5f)) export("etable_`1'_adj_p.xlsx", replace)

restore

}

end

event_finance positive_margin pos_margin "Positive Margin" -0.4 0.2 0.4
event_finance margin_w5 margin_w5 "Margin (Winsorized 5/95)"  -0.05 0.02 0.04
event_finance exp_labor_w5 exp_labor "Labor Expenses ($ thousand, Winsorized 5/95)" -750 250 1000
event_finance exp_capital_w5 exp_capital "Capital Expenses ($ thousand, Winsorized 5/95)" -500 100 200
event_finance ln_labor_exp ln_labor_exp "Labor Expenses (Log-transformed)" -0.5 0.5 1.5
event_finance ln_capital_exp ln_cap_exp "Capital Expenses (Log-transformed)" -0.5 0.3 1.0
event_finance netpatrev_w5 netpatrev "Net Patient Revenues ($ thousand, Winsorized 5/95)" -750 250 2000		
event_finance totcost_w5 totcost "Total Cost ($ thousand, Winsorized 5/95)" -750 250 2000 
event_finance pat_quantity pat_quantity "Patient Quantity (thousand)" -150 50 100
event_finance occpct occpct "Occupancy Rate (%)" -2 0.5 2.5


esttab using "csdid_estimates_ATT_finance_se.rtf", b(%9.3f) se s(n, label("N")) onecell compress wide bracket replace 
esttab using "csdid_estimates_ATT_finance_p.rtf", b(%9.3f) p s(n, label("N")) onecell compress wide bracket replace 

log close
exit
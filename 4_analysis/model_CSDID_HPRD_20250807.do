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
	cd "$output/CSDID/qtr level/both"

	if `exclude_az' {
		cd "$output/CSDID/qtr level/both/exclude_az"
	}
	
	if `exclude_ctri' {
		cd "$output/CSDID/qtr level/both/exclude_ctri"
	}

	if `pre_2020' {
		cd "$output/CSDID/qtr level/both/pre2020"
	}
	
	if `post_2020' {
		cd "$output/CSDID/qtr level/both/post2020"
	}


	if `wo_specific' {
		cd "$output/CSDID/qtr level/both/wo_specific"
	}
	
	if `w_specific' {
		cd "$output/CSDID/qtr level/both/w_specific"
	}	
}

if `new' {
	cd "$output/CSDID/qtr level/new"
	
	if `pre_2020' {
		cd "$output/CSDID/qtr level/new/pre2020"
	}
	
	if `post_2020' {
		cd "$output/CSDID/qtr level/new/post2020"
	}
}

if `updated' {
	cd "$output/CSDID/qtr level/updated"
	
	if `pre_2020' {
		cd "$output/CSDID/qtr level/updated/pre2020"
	}
	
	if `post_2020' {
		cd "$output/CSDID/qtr level/updated/post2020"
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


* Merge with baseline characteristics
merge m:1 CCNNUM using "$output/nh_denom_characteristics_updated.dta", keep(match)
drop _merge 

rename *, lower
encode state_cd, gen(state_id)

* Create first treat variable (for csdid package) 
gen first_treat = 0
	replace first_treat = effective_qtr_real if mandate_category > 1

* Keep the right control group
if `new' {
	drop if mandate_category == 3
}

if `updated' {
	drop if mandate_category == 2
}

* Calculate HCRIS-based staffing quartiles
rename total_fte_per_bed total_paid_hour_per_bed
winsor2 total_paid_hour_per_bed, cuts(1 99)


eststo clear
log using csdid_log, text replace

**********************************************************************	
* OUTCOME: PBJ STAFFING OUTCOMES (TOTAL HPRD, ETC.)
**********************************************************************

keep if year >= 2017
drop if mandate_category > 1 & mandate_after_2017 == 0

gen time_to_treat = qtr_since - effective_qtr_real
    replace time_to_treat = . if mandate_category == 1
	
* bin endpoint
gen time_to_treat_bin = time_to_treat
	replace time_to_treat_bin = -9 if time_to_treat <= -9
	replace time_to_treat_bin = 8 if time_to_treat >= 8
	
gen rel_qtr_le_n9 = (time_to_treat_bin == -9 & mandate_category > 1)
gen rel_qtr_ge_8 = (time_to_treat_bin == 8 & mandate_category > 1)


capture program drop event_staffing
program define event_staffing

quietly summarize time_to_treat
loc min_rel_time = r(min)
loc max_rel_time = r(max)
di `min_rel_time'
di `max_rel_time'

* dealing with edge cases
loc event_min = max(-8, `min_rel_time')
loc event_max = min(7, `max_rel_time')
loc bin_left_max = max(-9, `min_rel_time')
loc bin_right_min = min(8, `max_rel_time')

* show final intrevals
di `min_rel_time'
di `bin_left_max'
di `event_min'
di `event_max'
di `bin_right_min'
di `max_rel_time'



preserve

//Unadjusted
csdid `1', ivar(ccnnum) time(qtr_since) gvar(first_treat) cluster(state_id)
estat cevent, window(`bin_right_min', `max_rel_time') esave(csdid_`1'_bin_right) replace
estat event, window(`event_min', `event_max') esave(csdid_`1'_bin_event) replace
csdid_plot, style(rspike) title("`2', unadjusted") xtitle("Quarters to Mandate")
capture estat cevent, window(`min_rel_time', `bin_left_max') esave(csdid_`1'_bin_left) replace
capture estat simple, esave(csdid_`1'_unadj_simple) replace
eststo: estimates use csdid_`1'_unadj_simple
addplot: , xscale(range(-8, 7)) xlabel(-8(1)7) yscale(range(-0.2, 0.4)) ylabel(-0.2(0.2)0.4) legend(order(1 "Pre-Treatment" 3 "Post-Treatment"))
graph export "csdid_`1'_unadj_`i'.png", width(3000) replace

estimates use csdid_`1'_bin_event
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'.xlsx", replace)

estimates use csdid_`1'_unadj_simple
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'.xlsx", replace)


//Adjusted
csdid `1' paymcaid paymcare occpct totbeds_num part_of_a_chain profit_yn hospital_based_ltc, ///
	ivar(ccnnum) time(qtr_since) gvar(first_treat) cluster(state_id) 
estat cevent, window(`bin_right_min', `max_rel_time') esave(csdid_`1'_bin_right) replace
estat event, window(`event_min', `event_max') esave(csdid_`1'_bin_event) replace
csdid_plot, style(rspike) title("`2', adjusted") xtitle("Quarters to Mandate")
capture estat cevent, window(`min_rel_time', `bin_left_max') esave(csdid_`1'_bin_left) replace
capture estat simple, esave(csdid_`1'_adj_simple) replace
eststo: estimates use csdid_`1'_adj_simple
addplot: , xscale(range(-8, 7)) xlabel(-8(1)7) yscale(range(-0.2, 0.4)) ylabel(-0.2(0.2)0.4) legend(order(1 "Pre-Treatment" 3 "Post-Treatment"))
graph export "csdid_`1'_adj_`i'.png", width(3000) replace

estimates use csdid_`1'_bin_event
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'.xlsx", replace)

estimates use csdid_`1'_adj_simple
etable, cstat(_r_b) cstat(_r_ci, nformat(%9.5f)) export("etable_`1'.xlsx", replace)

restore

}

end 

event_staffing total_hprd "Total HPRD"
event_staffing hprd_cna "CNA HPRD"
event_staffing hprd_lpn "LPN HPRD"
event_staffing hprd_rn "RN HPRD"

esttab using "csdid_estimates_ATT_HPRD_se.rtf", b(%9.3f) ci s(n, label("N")) onecell compress wide bracket replace 
esttab using "csdid_estimates_ATT_HPRD_p.rtf", b(%9.3f) p s(n, label("N")) onecell compress wide bracket replace 

log close
exit
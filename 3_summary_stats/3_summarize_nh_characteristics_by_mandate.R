
setwd("<path>")

library(tableone)
library(survey)
options(max.print = 5000)


# import data 
sample = read.csv("nh_denom_characteristics_updated.csv", header = TRUE, sep = ",")
dput(names(sample))
table(sample$MANDATE_CATEGORY)

# variables to summarize

var = c("PAYMCAID", "PAYMCARE", "MISSING_LTCFOCUS", 
"TOTBEDS_NUM", "OCCPCT", "PART_OF_A_CHAIN", 
"PROFIT_YN", "HOSPITAL_BASED_LTC", 
"TOTAL_HPRD", "HPRD_RN", "HPRD_LPN", "HPRD_CNA", 
"NETPATREV", 
"OPEXP",  "TOTCOST", "MARGIN", "POSITIVE_MARGIN", 
"EXP_LABOR", "LN_LABOR_EXP",
"EXP_CAPITAL", "LN_CAPITAL_EXP",
"CLOSED", "OPENED_AFTER_2017", "CLOSED_BEFORE_2017")

catvar = c(
"MISSING_LTCFOCUS",
"PART_OF_A_CHAIN", 
"PROFIT_YN", "HOSPITAL_BASED_LTC", 
"POSITIVE_MARGIN", 
"CLOSED", "OPENED_AFTER_2017", "CLOSED_BEFORE_2017")


mandate_table_overall = CreateTableOne(vars = var, factorVars = catvar, data = sample, test = TRUE, includeNA = FALSE, smd = FALSE)
mandate_table_exportmandate_table_overall = print(mandate_table_overall, showAllLevels = FALSE, contDigits = 1, catDigits = 1, quote = FALSE, noSpaces = TRUE, format = "p", smd = FALSE)
write.csv(mandate_table_exportmandate_table_overall, file = "./nh_summary_table_overall.csv")

mandate_table = CreateTableOne(vars = var, factorVars = catvar, data = sample, test = TRUE, includeNA = FALSE, strata = "MANDATE_CATEGORY", smd = FALSE)
mandate_table_export = print(mandate_table, showAllLevels = FALSE, contDigits = 1, catDigits = 1, quote = FALSE, noSpaces = TRUE, format = "p", smd = FALSE)
write.csv(mandate_table_export, file = "./nh_summary_table_mandate_category.csv")



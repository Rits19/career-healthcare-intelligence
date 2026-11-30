# Phase 5, step 1: build ADaM-style datasets from the SDTM-style ones.
# Run from the project root:  Rscript R/05_sdtm_to_adam.R
# Base R only.
#
# SDTM = the data as collected (one file per domain).
# ADaM = analysis-ready data (derived flags, baseline, change from baseline).

sdtm <- function(name) read.csv(file.path("data", "sdtm", paste0(name, ".csv")), stringsAsFactors = FALSE)
dm <- sdtm("dm"); ae <- sdtm("ae"); lb <- sdtm("lb")
dir.create("data/adam", showWarnings = FALSE)

# ---- ADSL: one row per subject ---------------------------------------------
adsl <- data.frame(
  STUDYID = dm$STUDYID, USUBJID = dm$USUBJID, SITEID = dm$SITEID,
  AGE = dm$AGE, AGEU = dm$AGEU, SEX = dm$SEX, RACE = dm$RACE,
  TRT01P = dm$ARM, stringsAsFactors = FALSE
)
adsl$TRT01PN <- ifelse(adsl$TRT01P == "Placebo", 0, 1)
adsl$AGEGR1  <- ifelse(adsl$AGE < 65, "<65", ">=65")
adsl$TRTSDT  <- as.Date(dm$RFSTDTC)
adsl$TRTEDT  <- as.Date(dm$RFENDTC)
adsl$SAFFL   <- "Y"   # everyone in this made-up trial took at least one dose
adsl$ITTFL   <- "Y"
adsl$COMPLFL <- ifelse(adsl$USUBJID %in% lb$USUBJID[lb$VISIT == "WEEK 24"], "Y", "N")

# ---- ADAE: one row per adverse event ---------------------------------------
adae <- merge(ae, adsl[, c("USUBJID", "TRT01P", "TRT01PN", "TRTSDT", "SAFFL")], by = "USUBJID")
adae$ASTDT   <- as.Date(adae$AESTDTC)
adae$AENDT   <- as.Date(adae$AEENDTC)
adae$TRTEMFL <- ifelse(adae$ASTDT >= adae$TRTSDT, "Y", "")        # treatment-emergent
adae$ASTDY   <- as.integer(adae$ASTDT - adae$TRTSDT) + ifelse(adae$ASTDT >= adae$TRTSDT, 1L, 0L)
adae$AESEVN  <- match(adae$AESEV, c("MILD", "MODERATE", "SEVERE"))
adae <- adae[order(adae$USUBJID, adae$AESEQ), ]

# ---- ADLB: one row per subject per visit -----------------------------------
adlb <- merge(lb, adsl[, c("USUBJID", "TRT01P", "TRT01PN")], by = "USUBJID")
adlb$PARAMCD <- adlb$LBTESTCD
adlb$PARAM   <- "N-terminal pro-BNP (pg/mL)"
adlb$AVAL    <- adlb$LBSTRESN
adlb$AVISIT  <- adlb$VISIT
adlb$AVISITN <- adlb$VISITNUM
adlb$ADT     <- as.Date(adlb$LBDTC)
adlb$ABLFL   <- adlb$LBBLFL
base <- adlb[adlb$ABLFL == "Y", c("USUBJID", "AVAL")]
names(base)[2] <- "BASE"
adlb <- merge(adlb, base, by = "USUBJID")
adlb$CHG  <- adlb$AVAL - adlb$BASE
adlb$PCHG <- round(100 * adlb$CHG / adlb$BASE, 1)
adlb <- adlb[order(adlb$USUBJID, adlb$AVISITN),
             c("STUDYID", "USUBJID", "TRT01P", "TRT01PN", "PARAMCD", "PARAM", "AVISIT", "AVISITN",
               "ADT", "AVAL", "ABLFL", "BASE", "CHG", "PCHG")]

write.csv(adsl, "data/adam/adsl.csv", row.names = FALSE)
write.csv(adae, "data/adam/adae.csv", row.names = FALSE)
write.csv(adlb, "data/adam/adlb.csv", row.names = FALSE)

cat("ADSL:", nrow(adsl), "subjects | ADAE:", nrow(adae), "events | ADLB:", nrow(adlb), "records\n")
cat("Treatment-emergent AEs:", sum(adae$TRTEMFL == "Y"), "of", nrow(adae), "\n")
cat("Completers (week 24 value present):", sum(adsl$COMPLFL == "Y"), "of", nrow(adsl), "\n")

/*====================================================================
  Phase 5, SAS version, step 3: double programming, R vs SAS.

  Reads the ADaM CSVs that R wrote (data/adam/*.csv) and compares them
  with the ADaM datasets SAS built (library sasadam) using PROC COMPARE.

  Run 05_sdtm_to_adam.sas first. Change the %let root line below.
====================================================================*/
%let root = C:/path/to/career-healthcare-intelligence;

options nodate nonumber;
libname sasadam "&root./data/sas_adam";

/*----- Read the R-made ADaM files -----------------------------------*/
data work.r_adsl;
  infile "&root./data/adam/adsl.csv" dsd firstobs=2 truncover;
  length STUDYID $8 USUBJID $20 AGEU $5 SEX $1 RACE $30 TRT01P $12 AGEGR1 $4
         TRTSDT_c TRTEDT_c $10 SAFFL ITTFL COMPLFL $1;
  input STUDYID $ USUBJID $ SITEID AGE AGEU $ SEX $ RACE $ TRT01P $ TRT01PN
        AGEGR1 $ TRTSDT_c $ TRTEDT_c $ SAFFL $ ITTFL $ COMPLFL $;
  TRTSDT = input(TRTSDT_c, yymmdd10.);
  TRTEDT = input(TRTEDT_c, yymmdd10.);
  format TRTSDT TRTEDT yymmdd10.;
  drop TRTSDT_c TRTEDT_c;
run;

data work.r_adae;
  infile "&root./data/adam/adae.csv" dsd firstobs=2 truncover;
  length USUBJID $20 STUDYID $8 DOMAIN $2 AETERM $20 AEDECOD $20 AESEV $8
         AESER $1 AEREL $11 AESTDTC AEENDTC $10 TRT01P $12
         TRTSDT_c ASTDT_c AENDT_c $10 SAFFL $1 TRTEMFL $1;
  input USUBJID $ STUDYID $ DOMAIN $ AESEQ AETERM $ AEDECOD $ AESEV $ AESER $
        AEREL $ AESTDTC $ AEENDTC $ TRT01P $ TRT01PN TRTSDT_c $ SAFFL $
        ASTDT_c $ AENDT_c $ TRTEMFL $ ASTDY AESEVN;
  TRTSDT = input(TRTSDT_c, yymmdd10.);
  ASTDT  = input(ASTDT_c,  yymmdd10.);
  AENDT  = input(AENDT_c,  yymmdd10.);
  format TRTSDT ASTDT AENDT yymmdd10.;
  drop TRTSDT_c ASTDT_c AENDT_c;
run;

data work.r_adlb;
  infile "&root./data/adam/adlb.csv" dsd firstobs=2 truncover;
  length STUDYID $8 USUBJID $20 TRT01P $12 PARAMCD $8 PARAM $30 AVISIT $10
         ADT_c $10 ABLFL $1;
  input STUDYID $ USUBJID $ TRT01P $ TRT01PN PARAMCD $ PARAM $ AVISIT $
        AVISITN ADT_c $ AVAL ABLFL $ BASE CHG PCHG;
  ADT = input(ADT_c, yymmdd10.);
  format ADT yymmdd10.;
  drop ADT_c;
run;

/*----- Sort both sides by the same keys -----------------------------*/
proc sort data=work.r_adsl;      by USUBJID;         run;
proc sort data=sasadam.adsl out=work.s_adsl; by USUBJID;         run;
proc sort data=work.r_adae;      by USUBJID AESEQ;   run;
proc sort data=sasadam.adae out=work.s_adae; by USUBJID AESEQ;   run;
proc sort data=work.r_adlb;      by USUBJID AVISITN; run;
proc sort data=sasadam.adlb out=work.s_adlb; by USUBJID AVISITN; run;

/*----- Compare (base = R, compare = SAS) ----------------------------*/
title "ADSL: R vs SAS";
proc compare base=work.r_adsl compare=work.s_adsl method=absolute criterion=0.0001 listall;
  id USUBJID;
run;

title "ADAE: R vs SAS";
proc compare base=work.r_adae compare=work.s_adae method=absolute criterion=0.0001 listall;
  id USUBJID AESEQ;
run;

title "ADLB: R vs SAS";
proc compare base=work.r_adlb compare=work.s_adlb method=absolute criterion=0.0001 listall;
  id USUBJID AVISITN;
run;
title;

/* In each PROC COMPARE report, look for:
     "NOTE: No unequal values were found. All values compared are exactly equal."
   That is the double-programming "pass". Anything else lists the variables
   and subjects that differ, which is where you start debugging. */

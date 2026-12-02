/*====================================================================
  Phase 5, SAS version, step 1: SDTM-style CSVs -> ADaM-style datasets
  Same logic as R/05_sdtm_to_adam.R, so the two can be compared.

  BEFORE YOU RUN: change the path in the %let root line below to the
  folder where you saved this project (use forward slashes).
====================================================================*/
%let root = C:/path/to/career-healthcare-intelligence;

options dlcreatedir nodate nonumber;          /* dlcreatedir makes missing folders */
libname sasadam "&root./data/sas_adam";       /* ADaM datasets built by SAS go here */

/*----- 1. Read the SDTM CSV files -----------------------------------*/
data work.dm;
  infile "&root./data/sdtm/dm.csv" dsd firstobs=2 truncover;
  length STUDYID $8 DOMAIN $2 USUBJID $20 SUBJID $3 AGEU $5 SEX $1
         RACE $30 ARM $12 ARMCD $6 RFSTDTC RFENDTC $10 COUNTRY $3;
  input STUDYID $ DOMAIN $ USUBJID $ SUBJID $ SITEID AGE AGEU $ SEX $
        RACE $ ARM $ ARMCD $ RFSTDTC $ RFENDTC $ COUNTRY $;
run;

data work.ae;
  infile "&root./data/sdtm/ae.csv" dsd firstobs=2 truncover;
  length STUDYID $8 DOMAIN $2 USUBJID $20 AETERM $20 AEDECOD $20
         AESEV $8 AESER $1 AEREL $11 AESTDTC AEENDTC $10;
  input STUDYID $ DOMAIN $ USUBJID $ AESEQ AETERM $ AEDECOD $ AESEV $
        AESER $ AEREL $ AESTDTC $ AEENDTC $;
run;

data work.lb;
  infile "&root./data/sdtm/lb.csv" dsd firstobs=2 truncover;
  length STUDYID $8 DOMAIN $2 USUBJID $20 LBTESTCD $8 LBTEST $20 LBORRES $10
         LBORRESU $5 LBSTRESU $5 VISIT $10 LBDTC $10 LBBLFL $1;
  input STUDYID $ DOMAIN $ USUBJID $ LBSEQ LBTESTCD $ LBTEST $ LBORRES $
        LBORRESU $ LBSTRESN LBSTRESU $ VISITNUM VISIT $ LBDTC $ LBBLFL $;
run;

/*----- 2. ADSL: one row per subject ---------------------------------*/
data work.adsl0;
  set work.dm(rename=(ARM=TRT01P));
  length AGEGR1 $4 SAFFL ITTFL $1;
  TRT01PN = (TRT01P ne "Placebo");                 /* Placebo = 0, Drug = 1 */
  AGEGR1  = ifc(AGE < 65, "<65", ">=65");
  TRTSDT  = input(RFSTDTC, yymmdd10.);
  TRTEDT  = input(RFENDTC, yymmdd10.);
  format TRTSDT TRTEDT yymmdd10.;
  SAFFL = "Y";
  ITTFL = "Y";
run;

/* COMPLFL = "Y" if the subject has a Week 24 lab result */
proc sql;
  create table sasadam.adsl as
  select a.STUDYID, a.USUBJID, a.SITEID, a.AGE, a.AGEU, a.SEX, a.RACE,
         a.TRT01P, a.TRT01PN, a.AGEGR1,
         a.TRTSDT format=yymmdd10., a.TRTEDT format=yymmdd10.,
         a.SAFFL, a.ITTFL,
         case when b.USUBJID is not null then "Y" else "N" end as COMPLFL length=1
  from work.adsl0 a
  left join (select distinct USUBJID from work.lb where VISIT = "WEEK 24") b
    on a.USUBJID = b.USUBJID
  order by a.USUBJID;
quit;

/*----- 3. ADAE: one row per adverse event ---------------------------*/
proc sql;
  create table work.adae0 as
  select a.*, s.TRT01P, s.TRT01PN, s.TRTSDT, s.SAFFL
  from work.ae a
  inner join sasadam.adsl s on a.USUBJID = s.USUBJID;
quit;

data sasadam.adae;
  set work.adae0;
  length TRTEMFL $1;
  ASTDT = input(AESTDTC, yymmdd10.);
  AENDT = input(AEENDTC, yymmdd10.);
  format ASTDT AENDT yymmdd10.;
  if ASTDT >= TRTSDT then TRTEMFL = "Y";           /* treatment-emergent */
  else TRTEMFL = "";
  ASTDY  = ASTDT - TRTSDT + (ASTDT >= TRTSDT);     /* no day 0, as in CDISC */
  AESEVN = whichc(AESEV, "MILD", "MODERATE", "SEVERE");
run;

proc sort data=sasadam.adae; by USUBJID AESEQ; run;

/*----- 4. ADLB: one row per subject per visit -----------------------*/
proc sql;
  create table work.lb0 as
  select l.*, s.TRT01P, s.TRT01PN, b.BASE
  from work.lb l
  inner join sasadam.adsl s on l.USUBJID = s.USUBJID
  inner join (select USUBJID, LBSTRESN as BASE from work.lb where LBBLFL = "Y") b
    on l.USUBJID = b.USUBJID;
quit;

data sasadam.adlb;
  set work.lb0;
  length PARAMCD $8 PARAM $30 AVISIT $10 ABLFL $1;
  PARAMCD = LBTESTCD;
  PARAM   = "N-terminal pro-BNP (pg/mL)";
  AVISIT  = VISIT;
  AVISITN = VISITNUM;
  ADT     = input(LBDTC, yymmdd10.);
  format ADT yymmdd10.;
  AVAL    = LBSTRESN;
  ABLFL   = LBBLFL;
  CHG     = AVAL - BASE;
  PCHG    = round(100 * CHG / BASE, 0.1);
  keep STUDYID USUBJID TRT01P TRT01PN PARAMCD PARAM AVISIT AVISITN ADT
       AVAL ABLFL BASE CHG PCHG;
run;

proc sort data=sasadam.adlb; by USUBJID AVISITN; run;

/*----- 5. Quick check: should match the R log -----------------------*/
proc sql noprint;
  select count(*) into :n_adsl trimmed from sasadam.adsl;
  select count(*) into :n_adae trimmed from sasadam.adae;
  select count(*) into :n_te   trimmed from sasadam.adae where TRTEMFL = "Y";
  select count(*) into :n_adlb trimmed from sasadam.adlb;
  select count(*) into :n_comp trimmed from sasadam.adsl where COMPLFL = "Y";
quit;
%put NOTE: ADSL=&n_adsl subjects | ADAE=&n_adae events | ADLB=&n_adlb records;
%put NOTE: Treatment-emergent AEs=&n_te | Completers=&n_comp;
/* R gives: ADSL 120 | ADAE 104 | ADLB 453 | TEAEs 99 | completers 102 */

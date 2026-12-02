# SAS versions of the Phase 5 programs

These do the same job as the R programs, so the two can be compared (double programming).

| R program | SAS program | What it does |
|---|---|---|
| `R/05_sdtm_to_adam.R` | `sas/05_sdtm_to_adam.sas` | SDTM-style CSVs to ADSL, ADAE, ADLB |
| `R/06_tlf_programs.R` | `sas/06_tlf_programs.sas` | Tables, listing, figure |
| (compare step) | `sas/07_compare_with_r.sas` | `PROC COMPARE` of R vs SAS ADaM datasets |

## How to run
1. Put the project folder somewhere on your computer.
2. In **each** `.sas` file, change the line `%let root = C:/path/to/career-healthcare-intelligence;` to your folder. Use forward slashes.
3. Run in this order: `05`, then `06`, then `07`.

SAS writes its own ADaM datasets to `data/sas_adam/` and its tables and figure to `results/sas/`.

## Reference numbers from R
After running `05`, the SAS log should show the same counts as R:

| Check | R result |
|---|---|
| Subjects in ADSL | 120 |
| Adverse events in ADAE | 104 |
| Lab records in ADLB | 453 |
| Treatment-emergent AEs | 99 |
| Completers (Week 24 value present) | 102 |

After running `06`, these should match:

| Item | R result |
|---|---|
| Age, mean (SD): Placebo / Drug / Total | 64.5 (8.4) / 65.7 (9.5) / 65.1 (8.9) |
| Sex F: Placebo / Drug | 20 (33.3%) / 31 (51.7%) |
| Any TEAE: Placebo / Drug, Fisher p | 23 (38.3%) / 36 (60.0%), p = 0.028 |
| Any related TEAE | 5 (8.3%) / 21 (35.0%), p < 0.001 |
| Any serious TEAE | 1 (1.7%) / 5 (8.3%), p = 0.207 |
| Week 24 mean change from baseline | Placebo -52 (SD 276), Drug -590 (SD 369) |
| Week 24 geometric mean ratio, Drug vs Placebo | 0.57 (95% CI 0.53 to 0.62), p < 0.001 |
| Subjects analysed at Week 24 | 102 (Placebo 57, Drug 45) |

After running `07`, each `PROC COMPARE` report should say that no unequal values were found.

## Things that may need a small fix
- **Tested.** These ran in SAS OnDemand for Academics. Programs 05 and 07 ran cleanly, and program 06 ran after one fix (the `results` folder is now created before `results/sas`). The numbers matched the R results.
- **Warnings about expected counts.** `PROC FREQ` warns that chi-square may not be valid when counts are small. That's expected here, and the Fisher's exact test is the result to read.
- **SAS OnDemand paths.** In the browser version, upload the files to your SAS home folder and set `root` to something like `/home/u12345678/career-healthcare-intelligence`.
- **Line endings.** If a CSV is read as one long row, or the last column looks wrong, add `termstr=crlf` (or `termstr=lf`) to that `infile` statement.
- **Rounding.** `PCHG` is rounded to one decimal. R and SAS round exact halves differently, so a rare difference of 0.1 in `PCHG` is a rounding issue and not a logic error.
- **Variable length notes.** `PROC COMPARE` may mention variables with different lengths. That's about how they're stored, not their values.

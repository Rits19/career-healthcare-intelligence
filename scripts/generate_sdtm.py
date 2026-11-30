"""
Makes a small SYNTHETIC heart failure trial in SDTM style:
  data/sdtm/dm.csv  demographics
  data/sdtm/ae.csv  adverse events
  data/sdtm/lb.csv  lab results (NT-proBNP, a heart failure biomarker)

120 people, randomised 1:1 to Placebo or "Drug 10 mg", followed for 24 weeks.
The drug is built to lower NT-proBNP and to cause a bit more hypotension, so
the analysis later has something real to find. Nobody here is a real patient.
"""
import csv
import math
import os
import random
from datetime import date, timedelta

rng = random.Random(2026)
STUDY = "HFSYN01"
os.makedirs("data/sdtm", exist_ok=True)

N = 120
SITES = [101, 102, 103, 104, 105, 106]
arms = ["Placebo"] * (N // 2) + ["Drug 10 mg"] * (N // 2)
rng.shuffle(arms)

VISITS = [("BASELINE", 1, 1), ("WEEK 4", 2, 29), ("WEEK 12", 3, 85), ("WEEK 24", 4, 169)]
# average change in log(NT-proBNP) from baseline, by arm and visit
EFFECT = {"Placebo": [0, -0.05, -0.08, -0.10], "Drug 10 mg": [0, -0.25, -0.45, -0.55]}

AE_TERMS = ["Headache", "Dizziness", "Nausea", "Fatigue", "Hypotension", "Cough",
            "Diarrhoea", "Peripheral oedema", "Hyperkalaemia", "Palpitations"]
AE_WEIGHTS = {
    "Placebo":    [10, 8, 7, 9, 3, 6, 5, 8, 2, 4],
    "Drug 10 mg": [10, 12, 7, 9, 12, 6, 5, 6, 6, 4],
}

dm, ae, lb = [], [], []
for i in range(1, N + 1):
    site = SITES[(i - 1) % len(SITES)]
    usubjid = f"{STUDY}-{site}-{i:03d}"
    arm = arms[i - 1]
    start = date(2025, 1, 1) + timedelta(days=rng.randint(0, 180))

    # some people drop out early (a bit more on the drug)
    dropped = rng.random() < (0.10 if arm == "Placebo" else 0.15)
    last_day = rng.randint(20, 150) if dropped else 169
    end = start + timedelta(days=last_day - 1)

    dm.append({
        "STUDYID": STUDY, "DOMAIN": "DM", "USUBJID": usubjid, "SUBJID": f"{i:03d}",
        "SITEID": site, "AGE": max(40, min(85, round(rng.gauss(66, 9)))), "AGEU": "YEARS",
        "SEX": rng.choices(["M", "F"], [60, 40])[0],
        "RACE": rng.choices(["ASIAN", "WHITE", "BLACK OR AFRICAN AMERICAN", "OTHER"], [40, 40, 10, 10])[0],
        "ARM": arm, "ARMCD": "PBO" if arm == "Placebo" else "DRG10",
        "RFSTDTC": start.isoformat(), "RFENDTC": end.isoformat(), "COUNTRY": "IND",
    })

    # lab results
    base_log = rng.gauss(7.0, 0.5)
    seq = 0
    for k, (visit, vnum, day) in enumerate(VISITS):
        if day > last_day:
            continue
        log_val = base_log if k == 0 else base_log + EFFECT[arm][k] + rng.gauss(0, 0.2)
        val = round(math.exp(log_val))
        seq += 1
        lb.append({
            "STUDYID": STUDY, "DOMAIN": "LB", "USUBJID": usubjid, "LBSEQ": seq,
            "LBTESTCD": "NTPROBNP", "LBTEST": "N-terminal pro-BNP",
            "LBORRES": val, "LBORRESU": "pg/mL", "LBSTRESN": val, "LBSTRESU": "pg/mL",
            "VISITNUM": vnum, "VISIT": visit,
            "LBDTC": (start + timedelta(days=day - 1)).isoformat(),
            "LBBLFL": "Y" if k == 0 else "",
        })

    # adverse events
    n_ae = min(4, int(rng.expovariate(1 / (1.0 if arm == "Placebo" else 1.4))))
    for s in range(1, n_ae + 1):
        term = rng.choices(AE_TERMS, AE_WEIGHTS[arm])[0]
        if rng.random() < 0.05:                      # a few started before the first dose
            st = start - timedelta(days=rng.randint(1, 10))
        else:
            st = start + timedelta(days=rng.randint(0, last_day - 1))
        ae.append({
            "STUDYID": STUDY, "DOMAIN": "AE", "USUBJID": usubjid, "AESEQ": s,
            "AETERM": term, "AEDECOD": term,
            "AESEV": rng.choices(["MILD", "MODERATE", "SEVERE"], [60, 30, 10])[0],
            "AESER": "Y" if rng.random() < 0.05 else "N",
            "AEREL": "RELATED" if rng.random() < (0.15 if arm == "Placebo" else 0.40) else "NOT RELATED",
            "AESTDTC": st.isoformat(),
            "AEENDTC": (st + timedelta(days=rng.randint(1, 14))).isoformat(),
        })

for name, rows in [("dm", dm), ("ae", ae), ("lb", lb)]:
    with open(f"data/sdtm/{name}.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)
print(f"DM: {len(dm)} subjects | AE: {len(ae)} events | LB: {len(lb)} results")

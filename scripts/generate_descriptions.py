"""
Writes data/job_descriptions.csv: a free-text description for every job.

The original seed data only has a clean list of skills per job. Real postings
don't look like that, so here I turn each skill list into a paragraph with
different wordings (SDTM, "CDISC SDTM", "tables, listings and figures", etc.)
plus some noise (R&D, Excel, SAP) so the extractor has something to trip on.

It uses its own random seed, so it doesn't change the Phase 1/2 data.
"""
import csv
import random

rng = random.Random(7)

PHRASES = {
    "SAS": ["SAS", "Base SAS", "SAS programming"],
    "R": ["R", "R programming", "R (tidyverse)"],
    "Python": ["Python", "Python (pandas)"],
    "SQL": ["SQL", "SQL queries"],
    "CDISC SDTM": ["SDTM", "CDISC SDTM", "SDTM datasets"],
    "CDISC ADaM": ["ADaM", "CDISC ADaM", "ADaM datasets"],
    "TLF Generation": ["TLFs", "tables, listings and figures", "TLF generation"],
    "Clinical Trials": ["clinical trials", "clinical trial data", "Phase I-III studies"],
    "Regulatory Submissions": ["regulatory submissions", "FDA/EMA submissions", "submission packages"],
    "Hypothesis Testing": ["hypothesis testing", "statistical testing"],
    "Regression": ["regression", "regression modelling", "linear and logistic regression"],
    "Survival Analysis": ["survival analysis", "Kaplan-Meier methods", "time-to-event analysis"],
    "Power BI": ["Power BI", "PowerBI dashboards"],
    "Tableau": ["Tableau"],
    "Streamlit": ["Streamlit"],
    "Machine Learning": ["machine learning", "ML models"],
    "NLP": ["NLP", "natural language processing"],
    "LLMs": ["LLMs", "large language models", "GenAI"],
}

NOISE = [
    "You will also support the R&D team when needed.",
    "Experience with Excel is a plus.",
    "Knowledge of SAP is a nice-to-have.",
    "We work in an agile setup with short sprints.",
    "Good communication skills are important for this role.",
]

def read(name):
    with open(f"data/{name}.csv", newline="") as f:
        return list(csv.DictReader(f))

jobs = read("jobs")
companies = {c["company_id"]: c["name"] for c in read("companies")}
skill_names = {s["skill_id"]: s["name"] for s in read("skills")}

skills_by_job = {}
for row in read("job_skills"):
    skills_by_job.setdefault(row["job_id"], []).append(skill_names[row["skill_id"]])

out = []
for j in jobs:
    skills = skills_by_job[j["job_id"]][:]
    rng.shuffle(skills)
    words = [rng.choice(PHRASES[s]) for s in skills]
    cut = max(1, len(words) // 2)
    first, second = words[:cut], words[cut:]

    text = (f"{companies[j['company_id']]} is hiring a {j['title']} for our team in "
            f"{j['city']} ({j['work_mode'].lower()}). "
            f"Day to day you will work with {', '.join(first)}. ")
    if second:
        text += f"We are also looking for hands-on experience in {', '.join(second)}. "
    if rng.random() < 0.6:
        text += rng.choice(NOISE) + " "
    exp = int(j["min_experience"])
    text += "Freshers are welcome to apply." if exp == 0 else f"You should have at least {exp} year(s) of experience."
    out.append({"job_id": j["job_id"], "title": j["title"], "description": text})

with open("data/job_descriptions.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["job_id", "title", "description"])
    w.writeheader()
    w.writerows(out)
print(f"Wrote {len(out)} descriptions")

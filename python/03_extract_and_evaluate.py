"""
Runs the extractor on every job description and checks it against the real
skill list from the database (job_skills.csv). Run from the project root:

    python3 python/03_extract_and_evaluate.py
"""
import csv
import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(__file__))
from skill_extractor import extract_skills

def read(name):
    with open(f"data/{name}.csv", newline="") as f:
        return list(csv.DictReader(f))

skill_names = {s["skill_id"]: s["name"] for s in read("skills")}
truth = defaultdict(set)
for r in read("job_skills"):
    truth[r["job_id"]].add(skill_names[r["skill_id"]])

descriptions = read("job_descriptions")
tp, fp, fn = defaultdict(int), defaultdict(int), defaultdict(int)
rows, misses = [], []

for d in descriptions:
    found = extract_skills(d["description"])
    real = truth[d["job_id"]]
    for s in found & real: tp[s] += 1
    for s in found - real: fp[s] += 1
    for s in real - found:
        fn[s] += 1
        misses.append((d["job_id"], s, d["description"]))
    rows.append({"job_id": d["job_id"], "extracted_skills": "; ".join(sorted(found))})

os.makedirs("results", exist_ok=True)
with open("data/extracted_skills.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["job_id", "extracted_skills"])
    w.writeheader(); w.writerows(rows)

def pr(t, f_p, f_n):
    p = t / (t + f_p) if t + f_p else 0
    r = t / (t + f_n) if t + f_n else 0
    f1 = 2 * p * r / (p + r) if p + r else 0
    return p, r, f1

lines = ["SKILL EXTRACTION RESULTS", "=" * 24, f"Descriptions checked: {len(descriptions)}", ""]
T, FP, FN = sum(tp.values()), sum(fp.values()), sum(fn.values())
p, r, f1 = pr(T, FP, FN)
lines += [f"Overall precision: {p:.3f}", f"Overall recall:    {r:.3f}", f"Overall F1:        {f1:.3f}", "",
          f"{'Skill':<24}{'Recall':>8}{'Precision':>11}{'Missed':>8}", "-" * 51]
for s in sorted(skill_names.values(), key=lambda s: pr(tp[s], fp[s], fn[s])[1]):
    sp, sr, _ = pr(tp[s], fp[s], fn[s])
    lines.append(f"{s:<24}{sr:>8.2f}{sp:>11.2f}{fn[s]:>8}")

lines += ["", "A few examples of skills the extractor missed:", "-" * 51]
seen = set()
for job_id, skill, text in misses:
    if skill in seen: continue
    seen.add(skill)
    lines.append(f"[job {job_id}] missed '{skill}'")
    if len(seen) == 4: break

report = "\n".join(lines)
open("results/extraction_evaluation.txt", "w").write(report + "\n")
print(report)

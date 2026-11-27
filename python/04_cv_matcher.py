"""
Compares a CV with every job posting and ranks the best matches.

    python3 python/04_cv_matcher.py                  (uses data/sample_cv.txt)
    python3 python/04_cv_matcher.py path/to/cv.txt   (your own text file)

Match score = share of a job's required skills that appear on the CV.
Job requirements come from the *extracted* skills, not the database, because
with real postings that's all you'd have.
"""
import csv
import os
import sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(__file__))
from skill_extractor import extract_skills

cv_path = sys.argv[1] if len(sys.argv) > 1 else "data/sample_cv.txt"
cv_skills = extract_skills(open(cv_path).read())

def read(name):
    with open(f"data/{name}.csv", newline="") as f:
        return list(csv.DictReader(f))

jobs = {j["job_id"]: j for j in read("jobs")}
companies = {c["company_id"]: c["name"] for c in read("companies")}

results = []
for d in read("job_descriptions"):
    required = extract_skills(d["description"])
    if not required:
        continue
    matched = required & cv_skills
    missing = required - cv_skills
    j = jobs[d["job_id"]]
    results.append({
        "job_id": d["job_id"], "title": d["title"], "role_family": j["role_family"],
        "company": companies[j["company_id"]], "city": j["city"],
        "match_pct": round(100 * len(matched) / len(required), 1),
        "matched": "; ".join(sorted(matched)), "missing": "; ".join(sorted(missing)),
    })

results.sort(key=lambda r: (-r["match_pct"], r["job_id"]))

os.makedirs("results", exist_ok=True)
with open("data/cv_job_matches.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(results[0].keys()))
    w.writeheader(); w.writerows(results)

lines = ["CV MATCH RESULTS", "=" * 16, f"CV file: {cv_path}",
         f"Skills found on CV: {', '.join(sorted(cv_skills)) or 'none'}", "",
         "Average match by role family", "-" * 40]
by_family = defaultdict(list)
for r in results: by_family[r["role_family"]].append(r["match_pct"])
for fam, vals in sorted(by_family.items(), key=lambda kv: -sum(kv[1]) / len(kv[1])):
    lines.append(f"{fam:<26}{sum(vals)/len(vals):>6.1f}%  ({len(vals)} jobs)")

lines += ["", "Top 10 matching jobs", "-" * 40]
for r in results[:10]:
    lines.append(f"#{r['job_id']:<4}{r['title']} @ {r['company']} ({r['city']}): {r['match_pct']}%")
    if r["missing"]: lines.append(f"      missing: {r['missing']}")

gap = Counter(s for r in results[:30] for s in r["missing"].split("; ") if s)
lines += ["", "Skills missing most often in the 30 best-matching jobs", "-" * 40]
for s, n in gap.most_common(6):
    lines.append(f"{s:<24}{n} jobs")

report = "\n".join(lines)
open("results/cv_match_results.txt", "w").write(report + "\n")
print(report)

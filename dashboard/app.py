"""
Streamlit dashboard for the Career & Healthcare Intelligence project.

Run it from the project root with:
    streamlit run dashboard/app.py

Everything shown here comes from the synthetic CSV files in data/.
"""
import sys
from pathlib import Path

import altair as alt
import pandas as pd
import streamlit as st

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "python"))
from skill_extractor import extract_skills  # noqa: E402

st.set_page_config(page_title="Career & Healthcare Intelligence", page_icon="📊", layout="wide")


@st.cache_data
def load_data():
    data = ROOT / "data"
    jobs = pd.read_csv(data / "jobs.csv", parse_dates=["posted_date"])
    companies = pd.read_csv(data / "companies.csv").rename(columns={"name": "company"})
    skills = pd.read_csv(data / "skills.csv").rename(columns={"name": "skill"})
    job_skills = pd.read_csv(data / "job_skills.csv").merge(skills, on="skill_id")
    descriptions = pd.read_csv(data / "job_descriptions.csv")

    # skills as found by the extractor (this is what a CV would be compared with)
    descriptions["required"] = descriptions["description"].apply(lambda t: sorted(extract_skills(t)))

    jobs = jobs.merge(companies, on="company_id").merge(descriptions[["job_id", "required"]], on="job_id")
    jobs["month"] = jobs["posted_date"].dt.strftime("%Y-%m")
    return jobs, job_skills


jobs, job_skills = load_data()
sample_cv = (ROOT / "data" / "sample_cv.txt").read_text()

# ---------- header ----------
st.title("📊 Career & Healthcare Intelligence")
st.caption("Job-market trends for statistical programming, biostatistics, analytics and healthcare AI roles. "
           "All data is synthetic, so the numbers show the method, not the real market.")

# ---------- sidebar filters ----------
st.sidebar.header("Filters")
families = st.sidebar.multiselect("Role family", sorted(jobs["role_family"].unique()),
                                  default=sorted(jobs["role_family"].unique()))
industries = st.sidebar.multiselect("Industry", sorted(jobs["industry"].unique()),
                                    default=sorted(jobs["industry"].unique()))
modes = st.sidebar.multiselect("Work mode", ["Onsite", "Hybrid", "Remote"], default=["Onsite", "Hybrid", "Remote"])
exp_min, exp_max = int(jobs["min_experience"].min()), int(jobs["min_experience"].max())
exp = st.sidebar.slider("Minimum experience (years)", exp_min, exp_max, (exp_min, exp_max))

f = jobs[
    jobs["role_family"].isin(families)
    & jobs["industry"].isin(industries)
    & jobs["work_mode"].isin(modes)
    & jobs["min_experience"].between(*exp)
]
if f.empty:
    st.warning("No jobs match these filters. Try widening them.")
    st.stop()

tab_overview, tab_salary, tab_skills, tab_cv = st.tabs(["Overview", "Salary", "Skills", "CV matcher"])

# ---------- overview ----------
with tab_overview:
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Job postings", len(f))
    c2.metric("Average salary (LPA)", f"{f['salary_lpa'].mean():.1f}")
    c3.metric("Median experience (yrs)", f"{f['min_experience'].median():.0f}")
    c4.metric("Companies hiring", f["company"].nunique())

    left, right = st.columns(2)
    with left:
        st.subheader("Postings by role family")
        st.bar_chart(f["role_family"].value_counts())
    with right:
        st.subheader("Postings per month")
        st.line_chart(f.groupby("month").size())

    st.subheader("Work mode by industry")
    st.bar_chart(pd.crosstab(f["industry"], f["work_mode"]))

# ---------- salary ----------
with tab_salary:
    st.subheader("Salary by role family")
    box = alt.Chart(f).mark_boxplot(extent="min-max").encode(
        y=alt.Y("role_family:N", title=None),
        x=alt.X("salary_lpa:Q", title="Salary (LPA)"),
        color=alt.Color("role_family:N", legend=None),
    ).properties(height=280)
    st.altair_chart(box)

    st.subheader("Salary vs minimum experience")
    scatter = alt.Chart(f).mark_circle(size=60, opacity=0.7).encode(
        x=alt.X("min_experience:Q", title="Minimum experience (years)"),
        y=alt.Y("salary_lpa:Q", title="Salary (LPA)"),
        color="role_family:N",
        tooltip=["title", "company", "city", "salary_lpa", "min_experience"],
    ).properties(height=350)
    st.altair_chart(scatter)

    st.subheader("Average salary by company")
    by_company = (f.groupby("company")["salary_lpa"].agg(["count", "mean"]).round(1)
                  .rename(columns={"count": "postings", "mean": "avg_salary_lpa"})
                  .sort_values("avg_salary_lpa", ascending=False))
    st.dataframe(by_company)

# ---------- skills ----------
with tab_skills:
    st.subheader("Most requested skills")
    js = job_skills[job_skills["job_id"].isin(f["job_id"])]
    cats = st.multiselect("Skill category", sorted(js["category"].unique()), default=sorted(js["category"].unique()))
    js = js[js["category"].isin(cats)]
    top_n = st.slider("How many skills to show", 5, 18, 10)
    demand = (js.groupby("skill")["job_id"].nunique().sort_values(ascending=False).head(top_n)
              .rename("jobs").reset_index())
    demand["share_of_jobs_pct"] = (100 * demand["jobs"] / len(f)).round(1)
    bars = alt.Chart(demand).mark_bar().encode(
        x=alt.X("share_of_jobs_pct:Q", title="% of filtered jobs asking for it"),
        y=alt.Y("skill:N", sort="-x", title=None),
        tooltip=["skill", "jobs", "share_of_jobs_pct"],
    ).properties(height=30 * len(demand) + 40)
    st.altair_chart(bars)

# ---------- CV matcher ----------
with tab_cv:
    st.subheader("How well does a CV match these jobs?")
    st.write("Paste CV text or just a list of skills. The skills are picked out with the same keyword "
             "extractor used in Phase 3, then compared with each job's requirements.")
    cv_text = st.text_area("CV text", value=sample_cv, height=220)
    cv_skills = extract_skills(cv_text)

    if not cv_skills:
        st.info("No known skills found yet. Try adding things like Python, SQL, R, SAS or regression.")
    else:
        st.success("Skills found: " + ", ".join(sorted(cv_skills)))
        rows = []
        for _, job in f.iterrows():
            required = set(job["required"])
            if not required:
                continue
            rows.append({
                "job_id": job["job_id"], "title": job["title"], "company": job["company"],
                "city": job["city"], "match_pct": round(100 * len(required & cv_skills) / len(required), 1),
                "missing": ", ".join(sorted(required - cv_skills)),
            })
        matches = pd.DataFrame(rows).sort_values(["match_pct", "job_id"], ascending=[False, True])

        st.write(f"Average match across {len(matches)} jobs: **{matches['match_pct'].mean():.1f}%**")
        st.subheader("Top 10 matches")
        st.dataframe(matches.head(10), hide_index=True)

        st.subheader("Skills to work on")
        st.caption("Missing skills counted across the 30 best-matching jobs.")
        gaps = pd.Series([s for m in matches.head(30)["missing"] for s in m.split(", ") if s]).value_counts()
        if gaps.empty:
            st.write("Nothing missing in the top matches.")
        else:
            st.bar_chart(gaps)

st.divider()
st.caption("Built as a portfolio project. Data is synthetic. Not career or medical advice.")

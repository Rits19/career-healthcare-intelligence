"""
Keyword-based skill extractor.

Each skill has a few spellings I expect to see in a posting. I match them with
regex. Short names like R and SAS are case-sensitive, otherwise "r" or "sas"
inside normal words would cause false hits. I also stop matches that sit next
to a letter, digit or "&" so that "R&D" doesn't count as the R language.

This is deliberately simple. It will miss wordings I didn't think of, and
that's something I measure in 03_extract_and_evaluate.py.
"""
import re

SKILL_ALIASES = {
    "SAS": ["SAS", "Base SAS"],
    "R": ["R", "R programming"],
    "Python": ["Python"],
    "SQL": ["SQL"],
    "CDISC SDTM": ["SDTM"],
    "CDISC ADaM": ["ADaM"],
    "TLF Generation": ["TLF", "TLFs", "tables, listings and figures", "tables, listings, and figures"],
    "Clinical Trials": ["clinical trial", "clinical trials"],
    "Regulatory Submissions": ["regulatory submission", "regulatory submissions", "FDA/EMA submissions"],
    "Hypothesis Testing": ["hypothesis testing", "hypothesis tests"],
    "Regression": ["regression"],
    "Survival Analysis": ["survival analysis", "Kaplan-Meier", "time-to-event"],
    "Power BI": ["Power BI", "PowerBI"],
    "Tableau": ["Tableau"],
    "Streamlit": ["Streamlit"],
    "Machine Learning": ["machine learning", "ML"],
    "NLP": ["NLP", "natural language processing"],
    "LLMs": ["LLM", "LLMs", "large language models", "GenAI"],
}

def _compile(alias):
    # short aliases with capitals (R, SAS, SQL, ADaM...) must match case exactly
    case_sensitive = len(alias) <= 5 and any(c.isupper() for c in alias)
    flags = 0 if case_sensitive else re.IGNORECASE
    return re.compile(r"(?<![A-Za-z0-9&])" + re.escape(alias) + r"(?![A-Za-z0-9&])", flags)

_PATTERNS = {skill: [_compile(a) for a in aliases] for skill, aliases in SKILL_ALIASES.items()}

def extract_skills(text):
    """Return the set of skill names found in a piece of text."""
    return {skill for skill, pats in _PATTERNS.items() if any(p.search(text) for p in pats)}

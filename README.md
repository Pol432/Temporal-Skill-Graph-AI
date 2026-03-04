# Temporal Skill Graph

AI-powered skill inference engine for the DELPHOS vocational platform.
Infers 200 skills from any user — including high school students with zero tech experience — using a combination of onboarding quiz scoring, keyword-based text extraction, and a trained MindSpore neural network.

---

## Architecture

```
User Input (7 sources)
        │
        ▼
┌───────────────────────────────┐
│   inference/                  │
│   ├── onboarding_quiz.py      │  Quiz → initial skill scores
│   ├── text_inference.py       │  Keywords → explicit signals
│   ├── mindspore_model.py      │  Neural net → deep skill inference
│   └── skill_updater.py        │  EMA fusion → DB update
└───────────────────────────────┘
        │
        ▼
┌───────────────────────────────┐
│   PostgreSQL (DELPHOS DB)     │
│   habilidades_usuario         │  mastery, confidence, velocity, trend
│   inferencias_habilidades     │  audit log
│   sesiones_onboarding_*       │  quiz sessions
└───────────────────────────────┘
        │
        ▼
┌───────────────────────────────┐
│   inference/api.py  (tsg)     │
│   ├── get_skill_vector()      │  → Wide&Deep Recommender
│   ├── get_enriched_skills()   │  → Learning Path Optimizer
│   ├── initialize_user()       │  ← Onboarding hook
│   ├── process_task()          │  ← Task completion hook
│   └── process_transcript()    │  ← Transcript import hook
└───────────────────────────────┘
```

---

## Quick Start

### 1. Setup

```bash
cd workspace/temporal_graph
python -m venv venv && source venv/bin/activate
pip install -r ../../../requirements.txt

# Configure DB
cp .env.example .env
# Edit .env: DATABASE_URL=postgresql://user:pass@localhost:5432/delphos

# Run migrations
psql $DATABASE_URL -f db/migrations/000_base_tables.sql
psql $DATABASE_URL -f db/migrations/001_add_tsg_columns.sql

# Seed 200 skills
python db/seed_skills.py --reset

# Train the model
python inference/train_model.py
```

### 2. Run the demo

```bash
python demo.py --reset
```

### 3. Run tests

```bash
python tests/test_e2e.py
```

### 4. Check system metrics

```bash
python monitoring/metrics.py
```

---

## Integration

### Wide&Deep Recommender

```python
from inference.api import tsg

# Returns {slug: mastery_0_to_100} for all 200 skills
vector = tsg.get_skill_vector(user_id)
```

### Learning Path Optimizer

```python
# Returns full metadata per skill (mastery, confidence, velocity, trend)
enriched = tsg.get_enriched_skills(user_id)

# Returns gap to 100 for target skills
gaps = tsg.get_skill_gaps(user_id, ["python", "machine_learning"])
```

### Onboarding Hook

```python
result = tsg.initialize_user(user_id, quiz_answers)
# quiz_answers: {"q1": "A", "q2": "C", ...}
```

### Task Completion Hook

```python
result = tsg.process_task(
    user_id         = user_id,
    tarea_id        = task_id,
    submission_text = user_answer,
    time_spent_s    = seconds,
)
```

### Transcript / CV Import

```python
result = tsg.process_transcript(user_id, transcript_text)
```

---

## How Skill Inference Works

**1. Onboarding Quiz (15 questions)**
Maps situational answers to foundational skill scores.
Confidence: 0.30 (weak — only behavioral signals).

**2. Keyword Extraction (`text_inference.py`)**
Scans submission text for ~50 skill keyword sets.
Infers implicit skills via transfer rules (e.g. Python → problem_solving).
Fast, deterministic, language-agnostic.

**3. MindSpore Neural Network (`mindspore_model.py`)**
384-dim sentence embedding → 512 → 256 → 128 → 200 skill scores.
Trained on 31 labeled templates with augmentation (1500 samples).
Learns semantic patterns that keyword matching misses.

**4. EMA Fusion (`skill_updater.py`)**
Combines keyword (40%) + model (60%) signals per skill.
Updates DB using Exponential Moving Average:
- Low confidence user → α=0.70 (trust new data more)
- High confidence user → α=0.25 (stable, small updates)
Tracks velocity (pts/week) and trend (mejorando / estable / declinando).

**5. Aptitude Prediction**
Transfer learning rules from `skill_taxonomy.py` predict
*potential* for unlearned skills based on foundational strengths.
E.g. high `creatividad` → predicted aptitude for `diseno_ux`.

---

## Skill Taxonomy

200 skills across 4 categories:

| Category     | Count | Examples |
|-------------|-------|---------|
| `blanda`     | 88    | liderazgo, pensamiento_critico, resiliencia |
| `tecnica`    | 64    | python, machine_learning, docker |
| `herramienta`| 28    | figma, pandas, tableau |
| `creativa`   | 20    | diseno_ux, copywriting, prototipado |

---

## Performance

| Metric | Target | Actual |
|--------|--------|--------|
| Cold-start accuracy | >60% | ✓ |
| Task update latency | <5s  | ~3.5s (embedder cold) / ~200ms (warm) |
| Skills tracked | 200 | 200 ✓ |
| Data sources | 7 | quiz, task, transcript, social, behavior |

---

## Project Structure

```
temporal-skill-graph/
├── checkpoints/
│   └── task_eval_model.ckpt      # Trained MindSpore model
├── logs/
│   ├── training.json             # Training history
│   └── metrics.json              # Latest system metrics
├── workspace/temporal_graph/
│   ├── config.py                 # Env + path setup
│   ├── schemas.py                # SkillState, UserSkillProfile dataclasses
│   ├── skill_taxonomy.py         # 200-skill index + transfer learning rules
│   ├── db/
│   │   ├── connection.py         # SQLAlchemy engine
│   │   ├── repositories.py       # All DB read/write functions
│   │   ├── seed_skills.py        # Populate habilidades_catalogo
│   │   └── migrations/           # SQL migration files
│   ├── inference/
│   │   ├── onboarding_quiz.py    # 15-question quiz + scoring
│   │   ├── text_inference.py     # Keyword extraction + implicit transfer
│   │   ├── mindspore_model.py    # Neural network + embed pipeline
│   │   ├── train_model.py        # Training script
│   │   ├── skill_updater.py      # EMA fusion + DB update
│   │   └── api.py                # Unified public API (tsg singleton)
│   ├── monitoring/
│   │   └── metrics.py            # System health snapshot
│   └── tests/
│       └── test_e2e.py           # Full end-to-end test suite
├── demo.py                       # Interactive demo
└── README.md
```

---

## Next Steps (Post-Sprint)

1. Train on real anonymized user submissions (replace synthetic templates)
2. Add social profile importers (LinkedIn, GitHub)
3. Add behavioral signal processor (time-on-task, click patterns)
4. Replace file-based skill index with Redis cache for sub-ms reads
5. A/B test skill vectors with Wide&Deep recommender
6. Human-in-loop validation for model predictions
7. Retrain monthly as real data accumulates

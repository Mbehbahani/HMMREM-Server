# HMM-REM: Hidden Markov Model - Relational Event Model Framework

This repository contains a **unified framework** for combining Hidden Markov Models with Relational Event Models for analyzing relational event data.

**"Two-Stage HMREM Model for Analysing Relational Event Data"**

---

## Overview

The **HMM-REM framework** combines:

1️⃣ **Hidden Markov Model (HMM)** — to infer latent states governing the dynamics of relational events based on inter-event times  
2️⃣ **Relational Event Model (REM)** — to model event generation conditioned on the inferred HMM states

This approach captures **dynamic regime shifts** and **state-dependent interaction mechanisms** in relational event sequences.

---

## 🆕 Unified Framework (v2.0)

The new unified `HMMREM.R` framework provides:

- **Flexible number of states**: Use `n_states = 1` for REM only, or `n_states >= 2` for HMM-REM
- **Configurable statistics**: All REMSTIMATE statistics supported as input parameters
- **Flexible data input**: Specify column names for time, sender, receiver
- **Ordinal time detection**: Automatic warnings for non-continuous time data
- **Server-ready**: Clean API suitable for web service deployment

### Quick Start

```r
# Load the framework
source("HMMREM.R")
load_packages()

# Load your data
load("Apollo13_completeData.RData")

# Define statistics
stats <- c("inertia", "reciprocity", "outdegreeSender", "rrankSend")

# Fit 2-state HMM-REM
result <- fit_hmmrem(
  data = Merged_ALL_parts_Apollo,
  n_states = 2,
  statistics = stats,
  time_col = "time",
  sender_col = "sender1",
  receiver_col = "receiver1"
)

# View results
summary(result)
print(result$state_plot)
```

---

## Repository Contents

| File                          | Description                                           |
|-------------------------------|-------------------------------------------------------|
| **`HMMREM.R`**                | 🆕 **Unified HMM-REM framework** (main file)          |
| **`HMMREM_demo.Rmd`**         | 🆕 **Comprehensive demo and documentation**           |
| **`test_HMMREM.R`**           | 🆕 **Test script to verify installation**             |
| **`run_api.R`**               | 🆕 **API server startup script**                      |
| **`api/plumber.R`**           | 🆕 **REST API for HMM-REM (Plumber)**                |
| **`api/README.md`**           | 🆕 **API documentation**                              |
| `2stateHMREM.Rmd`             | Original 2-state simulation (legacy)                  |
| `3stateHMREM.Rmd`             | Original 3-state simulation (legacy)                  |
| `Apollo2StateCase.Rmd`        | Apollo 13 case study (legacy)                         |
| `predictive_performance.Rmd`  | Predictive performance evaluation functions           |
| `Apollo13_completeData.RData` | Apollo 13 event data                                  |

---

## 🌐 REST API

The HMM-REM framework includes a **Plumber-based REST API** for server deployment.

### Starting the API Server

```bash
# Default (localhost:8000)
Rscript run_api.R

# Custom host/port
Rscript run_api.R --host 0.0.0.0 --port 8080
```

### API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/health` | GET | Health check |
| `/statistics` | GET | List available REM statistics |
| `/fit` | POST | Fit HMM-REM model |
| `/fit_with_performance` | POST | Fit with predictive performance metrics |
| `/plot/states` | POST | Get state plot (PNG) |
| `/plot/states/base64` | POST | Get state plot (base64 encoded) |
| `/example/apollo13` | GET | Run Apollo 13 example |
| `/compare` | POST | Compare different state configurations |

### Swagger UI

Access interactive API documentation at: `http://localhost:8000/__docs__/`

### Example: Python Client

```python
import requests

# Fit a 2-state HMM-REM model
response = requests.post(
    "http://localhost:8000/fit",
    json={
        "events": [
            {"time": 1.0, "sender": "A", "receiver": "B"},
            {"time": 2.5, "sender": "B", "receiver": "A"},
            # ... more events
        ],
        "n_states": 2,
        "statistics": ["inertia", "reciprocity"]
    }
)
result = response.json()
print(f"BIC improvement: {result['model_comparison']['BIC_improvement']}")
```

See `api/README.md` for full API documentation.

---

## Available Statistics

### Endogenous (Network) Statistics
```
inertia, reciprocity
outdegreeSender, indegreeSender, outdegreeReceiver, indegreeReceiver
totaldegreeSender, totaldegreeReceiver, totaldegreeDyad
degreeMax, degreeMin, degreeDiff
otp, itp, osp, isp, sp
psABBA, psABBY, psABXA, psABAY
rrankSend, rrankReceive
```

### Exogenous (Attribute) Statistics
```
difference_<varname>  (e.g., difference_sex)
same_<varname>
average_<varname>
minimum_<varname>, maximum_<varname>
tie_<varname>  (requires attr_dyads)
```

---

## API Reference

### `fit_hmmrem()`

Main function to fit HMM-REM models.

```r
fit_hmmrem(
  data,                    # Event data (required)
  n_states = 2,            # Number of states (1 = REM only)
  statistics,              # Character vector of statistics (required)
  attr_actors = NULL,      # Actor attributes data.frame
  attr_dyads = NULL,       # Named list of dyadic matrices
  time_col = "time",       # Time column name
  sender_col = "sender",   # Sender column name
  receiver_col = "receiver", # Receiver column name
  scaling = "std",         # Scaling: "std", "prop", "none"
  hmm_distribution = "exp", # HMM distribution
  rem_method = "MLE",      # REM method
  verbose = TRUE,          # Print progress
  plot_states = TRUE       # Create visualization
)
```

---

## Notes on Time Data

⚠️ **Ordinal Time Warning**: The HMM component relies on inter-event time differences (Δt) to identify hidden states. If your time data is ordinal/categorical, the framework will warn you that:

1. Standard HMM based on Δt may not work correctly
2. Consider using `n_states = 1` to skip HMM
3. A modified algorithm with covariate-based state detection may be needed

---

## Dependencies

The code relies on the following R packages:

- `remify`  
- `remstats`  
- `remstimate`  
- `momentuHMM`  
- `dplyr`
- `ggplot2`
- `zoo`
- `fastDummies`  
- `ggplot2`  
- `plotly`  
- `readxl`  
- `fastDummies`  
- `abind`

You can install these packages using:

```r
install.packages(c("remify", "remstats", "remstimate", "momentuHMM", "dplyr", "ggplot2", "plotly", "readxl", "fastDummies", "abind"))

# HMM-REM API

A RESTful API for Hidden Markov Model - Relational Event Model (HMM-REM) analysis using the Plumber framework.

## Quick Start

### Starting the Server

```bash
# Default settings (127.0.0.1:8000)
Rscript run_api.R

# Custom host and port
Rscript run_api.R --host 0.0.0.0 --port 8080
```

### Access the API

- **API Base URL**: `http://127.0.0.1:8000`
- **Swagger UI**: `http://127.0.0.1:8000/__docs__/`

## API Endpoints

### 1. Health Check

```
GET /health
```

Check if the API server is running.

**Response:**
```json
{
  "status": "healthy",
  "timestamp": "2024-01-15T10:30:00",
  "version": "2.0.0"
}
```

### 2. Get Available Statistics

```
GET /statistics
```

Returns a list of all available REM statistics.

**Response:**
```json
{
  "endogenous": ["inertia", "reciprocity", "indegreeSender", ...],
  "exogenous": ["difference_<var>", "same_<var>", "tie_<var>"]
}
```

### 3. Fit HMM-REM Model

```
POST /fit
```

Fit an HMM-REM model to event data.

**Request Body:**
```json
{
  "events": [
    {"time": 1.0, "sender": "A", "receiver": "B"},
    {"time": 2.5, "sender": "B", "receiver": "C"},
    ...
  ],
  "attr_actors": [
    {"name": "A", "time": 0, "team": "1"},
    {"name": "B", "time": 0, "team": "2"},
    ...
  ],
  "n_states": 2,
  "statistics": ["inertia", "reciprocity"],
  "scaling": "std",
  "time_col": "time",
  "sender_col": "sender",
  "receiver_col": "receiver"
}
```

**Parameters:**
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| events | array | required | Event data with time, sender, receiver |
| attr_actors | array | null | Actor attributes |
| n_states | int | 2 | Number of hidden states (1 = REM only) |
| statistics | array | ["inertia", "reciprocity"] | REM statistics |
| scaling | string | "std" | Scaling method: "std", "prop", "none" |
| time_col | string | "time" | Name of time column |
| sender_col | string | "sender" | Name of sender column |
| receiver_col | string | "receiver" | Name of receiver column |

**Response:**
```json
{
  "success": true,
  "n_events": 1000,
  "n_actors": 15,
  "n_states": 2,
  "hmm": {
    "transition_matrix": {...},
    "step_parameters": [0.01, 0.05],
    "state_distribution": {"1": 450, "2": 550}
  },
  "rem_simple": {
    "coefficients": {...},
    "BIC": 1234.5,
    "AIC": 1200.0
  },
  "rem_state": {
    "coefficients": {...},
    "BIC": 1150.0,
    "AIC": 1100.0
  },
  "model_comparison": {
    "simple_BIC": 1234.5,
    "state_BIC": 1150.0,
    "BIC_improvement": 84.5,
    "state_model_preferred": true
  }
}
```

### 4. Fit with Predictive Performance

```
POST /fit_with_performance
```

Fit model and compute predictive performance metrics.

**Additional Parameters:**
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| train_ratio | float | 0.8 | Proportion of data for training |

**Response includes:**
```json
{
  "...model results...",
  "predictive_performance": {
    "n_train": 800,
    "n_test": 200,
    "simple_model": {
      "pseudo_r2": 0.45,
      "BIC": 1234.5
    },
    "state_model": {
      "pseudo_r2": 0.52,
      "BIC": 1150.0
    },
    "improvement": {
      "pseudo_r2_improvement": 0.07,
      "BIC_improvement": 84.5,
      "deviance_reduction_pct": 12.5
    }
  }
}
```

### 5. Get State Plot (PNG)

```
POST /plot/states
```

Returns a PNG image of the hidden state assignments over time.

**Content-Type:** `image/png`

### 6. Get State Plot (Base64)

```
POST /plot/states/base64
```

Returns the state plot as a base64-encoded string.

**Response:**
```json
{
  "success": true,
  "image_base64": "iVBORw0KGgoAAAANSUhEU...",
  "content_type": "image/png"
}
```

### 7. Apollo 13 Example

```
GET /example/apollo13?n_states=2&n_events=1000
```

Run HMM-REM analysis on the Apollo 13 mission data.

**Parameters:**
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| n_states | int | 2 | Number of hidden states |
| n_events | int | 1000 | Number of events to analyze |

### 8. Compare State Configurations

```
POST /compare
```

Compare models with different numbers of states.

**Additional Parameters:**
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| max_states | int | 3 | Maximum number of states to compare (2-5) |

**Response:**
```json
{
  "success": true,
  "comparison": {
    "states_1": {"BIC": 1500},
    "states_2": {"state_BIC": 1200},
    "states_3": {"state_BIC": 1180}
  },
  "best_model": "states_3",
  "recommendation": "The states_3 model has the lowest BIC."
}
```

## Example Usage

### Python Client

```python
import requests
import json

BASE_URL = "http://127.0.0.1:8000"

# Health check
response = requests.get(f"{BASE_URL}/health")
print(response.json())

# Fit model
events = [
    {"time": 1.0, "sender": "A", "receiver": "B"},
    {"time": 2.5, "sender": "B", "receiver": "A"},
    # ... more events
]

response = requests.post(
    f"{BASE_URL}/fit",
    json={
        "events": events,
        "n_states": 2,
        "statistics": ["inertia", "reciprocity"]
    }
)
result = response.json()
print(f"BIC improvement: {result['model_comparison']['BIC_improvement']}")
```

### R Client

```r
library(httr)
library(jsonlite)

BASE_URL <- "http://127.0.0.1:8000"

# Health check
response <- GET(paste0(BASE_URL, "/health"))
print(content(response, "parsed"))

# Fit model with Apollo 13 example
response <- GET(paste0(BASE_URL, "/example/apollo13?n_states=2"))
result <- content(response, "parsed")
print(paste("BIC improvement:", result$model_comparison$BIC_improvement))
```

### cURL

```bash
# Health check
curl http://127.0.0.1:8000/health

# Get statistics
curl http://127.0.0.1:8000/statistics

# Apollo 13 example
curl "http://127.0.0.1:8000/example/apollo13?n_states=2"

# Fit model with data
curl -X POST http://127.0.0.1:8000/fit \
  -H "Content-Type: application/json" \
  -d '{"events": [{"time": 1, "sender": "A", "receiver": "B"}], "n_states": 2}'
```

## Requirements

### R Packages

**Required:**
- plumber
- jsonlite
- base64enc
- remstats
- remstimate
- remify
- momentuHMM
- dplyr
- ggplot2

**Optional:**
- plotly (for interactive plots)

### Installation

```r
install.packages(c("plumber", "jsonlite", "base64enc"))
# The HMMREM.R framework will install other packages automatically
```

## Deployment

### Local Development

```bash
Rscript run_api.R
```

### Docker (Recommended for Production)

Create a `Dockerfile`:

```dockerfile
FROM rocker/r-ver:4.3.0

RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev

RUN R -e "install.packages(c('plumber', 'jsonlite', 'base64enc', 'remstats', 'remstimate', 'remify', 'momentuHMM', 'dplyr', 'ggplot2'))"

WORKDIR /app
COPY . /app

EXPOSE 8000

CMD ["Rscript", "run_api.R", "--host", "0.0.0.0"]
```

Build and run:

```bash
docker build -t hmmrem-api .
docker run -p 8000:8000 hmmrem-api
```

### RStudio Connect / Posit Connect

The API can be deployed directly to RStudio Connect:

1. Open the project in RStudio
2. Click "Publish" → "Publish to Connect"
3. Select `api/plumber.R` as the entry point

## Troubleshooting

### Common Issues

1. **"Failed to load packages"**: Ensure all required packages are installed
2. **"Missing 'events' in request body"**: Check that your JSON structure is correct
3. **"object 'State2' not found"**: This is handled internally; update HMMREM.R if it persists

### Logs

The API logs are printed to the console. For production, redirect to a file:

```bash
Rscript run_api.R > api.log 2>&1
```

## License

MIT License

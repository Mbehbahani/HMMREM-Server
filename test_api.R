#' =============================================================================
#' HMM-REM API Test Client
#' =============================================================================
#' 
#' This script tests the Plumber API endpoints.
#' Make sure the API server is running before executing this script.
#' 
#' Usage:
#'   1. Start the API: Rscript run_api.R
#'   2. In another terminal: Rscript test_api.R
#' 
#' =============================================================================

library(httr)
library(jsonlite)

# API base URL
BASE_URL <- "http://127.0.0.1:8000"

# Helper function to make requests
make_request <- function(method, endpoint, body = NULL) {
  url <- paste0(BASE_URL, endpoint)
  
  tryCatch({
    if (method == "GET") {
      response <- GET(url)
    } else if (method == "POST") {
      response <- POST(
        url, 
        body = toJSON(body, auto_unbox = TRUE),
        content_type_json()
      )
    }
    
    content(response, "parsed", simplifyVector = TRUE)
  }, error = function(e) {
    cat("Error:", e$message, "\n")
    cat("Is the API server running?\n")
    NULL
  })
}

# Test health endpoint
test_health <- function() {
  cat("\n========================================\n")
  cat("Testing: GET /health\n")
  cat("========================================\n")
  
  result <- make_request("GET", "/health")
  if (!is.null(result)) {
    cat("Status:", result$status, "\n")
    cat("Message:", result$message, "\n")
    cat("Version:", result$version, "\n")
  }
}

# Test statistics endpoint
test_statistics <- function() {
  cat("\n========================================\n")
  cat("Testing: GET /statistics\n")
  cat("========================================\n")
  
  result <- make_request("GET", "/statistics")
  if (!is.null(result)) {
    cat("Endogenous statistics:\n")
    print(result$endogenous)
    cat("\nExogenous statistics:\n")
    print(result$exogenous)
  }
}

# Test fit endpoint with sample data
test_fit <- function() {
  cat("\n========================================\n")
  cat("Testing: POST /fit (with sample data)\n")
  cat("========================================\n")
  
  # Create sample data
  set.seed(42)
  n_events <- 100
  actors <- paste0("Actor", 1:5)
  
  sample_data <- data.frame(
    time = sort(cumsum(rexp(n_events, 0.01))),
    sender = sample(actors, n_events, replace = TRUE),
    receiver = sample(actors, n_events, replace = TRUE)
  )
  
  # Ensure sender != receiver
  for (i in 1:nrow(sample_data)) {
    while (sample_data$sender[i] == sample_data$receiver[i]) {
      sample_data$receiver[i] <- sample(actors, 1)
    }
  }
  
  # Request body
  body <- list(
    data = sample_data,
    n_states = 2,
    statistics = list(
      endogenous = c("inertia", "reciprocity"),
      exogenous = list()
    )
  )
  
  result <- make_request("POST", "/fit", body)
  if (!is.null(result)) {
    if (!is.null(result$error)) {
      cat("Error:", result$error, "\n")
      if (!is.null(result$details)) cat("Details:", result$details, "\n")
    } else {
      cat("Success!\n")
      cat("Number of states:", result$n_states, "\n")
      cat("State proportions:\n")
      print(result$state_proportions)
      cat("\nREM coefficients:\n")
      print(head(result$rem_coefficients, 10))
    }
  }
}

# Test Apollo 13 example
test_apollo13 <- function() {
  cat("\n========================================\n")
  cat("Testing: GET /example/apollo13\n")
  cat("========================================\n")
  
  result <- make_request("GET", "/example/apollo13?n_states=2")
  if (!is.null(result)) {
    if (!is.null(result$error)) {
      cat("Error:", result$error, "\n")
      if (!is.null(result$details)) cat("Details:", result$details, "\n")
    } else {
      cat("Success!\n")
      cat("Number of states:", result$n_states, "\n")
      cat("Number of events:", result$n_events, "\n")
      cat("\nState proportions:\n")
      print(result$state_proportions)
      cat("\nHMM parameters:\n")
      print(result$hmm_parameters)
    }
  }
}

# Test fit with predictive performance
test_fit_with_performance <- function() {
  cat("\n========================================\n")
  cat("Testing: POST /fit_with_performance\n")
  cat("========================================\n")
  
  # Create sample data
  set.seed(42)
  n_events <- 100
  actors <- paste0("Actor", 1:5)
  
  sample_data <- data.frame(
    time = sort(cumsum(rexp(n_events, 0.01))),
    sender = sample(actors, n_events, replace = TRUE),
    receiver = sample(actors, n_events, replace = TRUE)
  )
  
  # Ensure sender != receiver
  for (i in 1:nrow(sample_data)) {
    while (sample_data$sender[i] == sample_data$receiver[i]) {
      sample_data$receiver[i] <- sample(actors, 1)
    }
  }
  
  # Request body
  body <- list(
    data = sample_data,
    n_states = 2,
    statistics = list(
      endogenous = c("inertia"),
      exogenous = list()
    ),
    predictive_params = list(
      train_proportion = 0.8,
      top_k = c(1, 5, 10)
    )
  )
  
  result <- make_request("POST", "/fit_with_performance", body)
  if (!is.null(result)) {
    if (!is.null(result$error)) {
      cat("Error:", result$error, "\n")
      if (!is.null(result$details)) cat("Details:", result$details, "\n")
    } else {
      cat("Success!\n")
      cat("\nHMM-REM Results:\n")
      cat("Number of states:", result$model_results$n_states, "\n")
      cat("\nPredictive Performance:\n")
      print(result$predictive_performance)
    }
  }
}

# Test compare endpoint
test_compare <- function() {
  cat("\n========================================\n")
  cat("Testing: POST /compare\n")
  cat("========================================\n")
  
  # Create sample data
  set.seed(42)
  n_events <- 100
  actors <- paste0("Actor", 1:5)
  
  sample_data <- data.frame(
    time = sort(cumsum(rexp(n_events, 0.01))),
    sender = sample(actors, n_events, replace = TRUE),
    receiver = sample(actors, n_events, replace = TRUE)
  )
  
  # Ensure sender != receiver
  for (i in 1:nrow(sample_data)) {
    while (sample_data$sender[i] == sample_data$receiver[i]) {
      sample_data$receiver[i] <- sample(actors, 1)
    }
  }
  
  # Request body
  body <- list(
    data = sample_data,
    state_counts = c(1, 2, 3),
    statistics = list(
      endogenous = c("inertia"),
      exogenous = list()
    )
  )
  
  result <- make_request("POST", "/compare", body)
  if (!is.null(result)) {
    if (!is.null(result$error)) {
      cat("Error:", result$error, "\n")
      if (!is.null(result$details)) cat("Details:", result$details, "\n")
    } else {
      cat("Success!\n")
      cat("\nComparison Results:\n")
      print(result$comparison_table)
      cat("\nBest model:", result$best_model, "states\n")
    }
  }
}

# Run all tests
cat("HMM-REM API Test Suite\n")
cat("======================\n")
cat("Make sure the API server is running!\n")
cat("Start with: Rscript run_api.R\n")

# Ask user if they want to proceed
if (interactive()) {
  response <- readline("Proceed with tests? (y/n): ")
  if (tolower(response) != "y") {
    cat("Tests cancelled.\n")
    quit()
  }
}

# Run tests
test_health()
test_statistics()
test_apollo13()
# test_fit()  # Uncomment to test with sample data
# test_fit_with_performance()  # Uncomment for performance test
# test_compare()  # Uncomment to compare models

cat("\n========================================\n")
cat("Tests completed!\n")
cat("========================================\n")

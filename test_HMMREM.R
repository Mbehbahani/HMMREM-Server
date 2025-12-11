#' =============================================================================
#' HMMREM Test Script
#' =============================================================================
#' 
#' Quick test to verify the HMMREM framework works correctly.
#' Run this script to test the installation and basic functionality.
#' 
#' =============================================================================

# Set working directory (adjust if needed)
# setwd("path/to/your/directory")

cat("========================================\n")
cat("HMMREM Framework Test\n")
cat("========================================\n\n")

# Source the HMMREM functions
cat("Loading HMMREM framework...\n")
source("HMMREM.R")

# Load packages
cat("\n")
load_packages()

# Test 1: Print available statistics
cat("\n----------------------------------------\n")
cat("TEST 1: Available Statistics\n")
cat("----------------------------------------\n")
print_available_statistics()

# Test 2: Load Apollo 13 data
cat("\n----------------------------------------\n")
cat("TEST 2: Loading Apollo 13 Data\n")
cat("----------------------------------------\n")

tryCatch({
  load("Apollo13_completeData.RData")
  cat("Data loaded successfully!\n")
  cat(paste("Dimensions:", nrow(Merged_ALL_parts_Apollo), "x", 
            ncol(Merged_ALL_parts_Apollo), "\n"))
  cat(paste("Columns:", paste(colnames(Merged_ALL_parts_Apollo), collapse = ", "), "\n"))
}, error = function(e) {
  cat(paste("Error loading data:", e$message, "\n"))
  cat("Make sure Apollo13_completeData.RData is in the working directory.\n")
})

# Test 3: Data validation
cat("\n----------------------------------------\n")
cat("TEST 3: Data Validation\n")
cat("----------------------------------------\n")

tryCatch({
  events_df <- validate_event_data(
    data = Merged_ALL_parts_Apollo,
    time_col = "time",
    sender_col = "sender1",
    receiver_col = "receiver1"
  )
  cat("Data validation: PASSED\n")
}, error = function(e) {
  cat(paste("Data validation: FAILED -", e$message, "\n"))
})

# Test 4: Prepare actor attributes
cat("\n----------------------------------------\n")
cat("TEST 4: Actor Attributes\n")
cat("----------------------------------------\n")

tryCatch({
  actors <- sort(unique(c(
    Merged_ALL_parts_Apollo$sender1, 
    Merged_ALL_parts_Apollo$receiver1
  )))
  
  attr_actors <- data.frame(
    name = actors,
    time = 0,
    team = ifelse(actors %in% c("CDR", "LMP", "CMP"), "air", "ground"),
    stringsAsFactors = FALSE
  )
  
  attr_actors <- validate_actor_attributes(attr_actors, events_df)
  cat("Actor attributes: PASSED\n")
  print(attr_actors)
}, error = function(e) {
  cat(paste("Actor attributes: FAILED -", e$message, "\n"))
})

# Test 5: Fit 2-state HMM-REM (quick test with subset)
cat("\n----------------------------------------\n")
cat("TEST 5: Fit 2-State HMM-REM\n")
cat("----------------------------------------\n")

tryCatch({
  # Use subset for faster testing
  test_data <- Merged_ALL_parts_Apollo[1:1000, ]
  
  result <- fit_hmmrem(
    data = test_data,
    n_states = 2,
    statistics = c("rrankSend", "reciprocity", "outdegreeSender"),
    attr_actors = attr_actors,
    time_col = "time",
    sender_col = "sender1",
    receiver_col = "receiver1",
    scaling = "prop",
    verbose = TRUE,
    plot_states = FALSE
  )
  
  cat("\n2-state HMM-REM: PASSED\n")
  cat("\nSimple REM Coefficients:\n")
  print(result$rem_simple$coefficients)
  
  cat("\nState REM Coefficients:\n")
  print(result$rem_state$coefficients)
  
}, error = function(e) {
  cat(paste("\n2-state HMM-REM: FAILED -", e$message, "\n"))
  print(traceback())
})

# Test 6: Fit REM only (n_states = 1)
cat("\n----------------------------------------\n")
cat("TEST 6: Fit REM Only (n_states = 1)\n")
cat("----------------------------------------\n")

tryCatch({
  test_data <- Merged_ALL_parts_Apollo[1:500, ]
  
  result_rem <- fit_hmmrem(
    data = test_data,
    n_states = 1,
    statistics = c("inertia", "reciprocity"),
    attr_actors = attr_actors,
    time_col = "time",
    sender_col = "sender1",
    receiver_col = "receiver1",
    verbose = TRUE
  )
  
  cat("\nREM only: PASSED\n")
  print(result_rem$rem_simple$coefficients)
  
}, error = function(e) {
  cat(paste("\nREM only: FAILED -", e$message, "\n"))
})

# Test 7: Fit 3-state HMM-REM
cat("\n----------------------------------------\n")
cat("TEST 7: Fit 3-State HMM-REM\n")
cat("----------------------------------------\n")

tryCatch({
  test_data <- Merged_ALL_parts_Apollo[1:1000, ]
  
  result_3state <- fit_hmmrem(
    data = test_data,
    n_states = 3,
    statistics = c("rrankSend", "reciprocity"),
    attr_actors = attr_actors,
    time_col = "time",
    sender_col = "sender1",
    receiver_col = "receiver1",
    scaling = "prop",
    verbose = TRUE,
    plot_states = FALSE
  )
  
  cat("\n3-state HMM-REM: PASSED\n")
  cat("\nTransition Matrix:\n")
  print(round(result_3state$hmm$transition_matrix, 3))
  
}, error = function(e) {
  cat(paste("\n3-state HMM-REM: FAILED -", e$message, "\n"))
})

# Summary
cat("\n========================================\n")
cat("TEST SUMMARY\n")
cat("========================================\n")
cat("All basic tests completed.\n")
cat("Review output above for any FAILED tests.\n")
cat("\nFor full demonstration, run:\n")
cat("  rmarkdown::render('HMMREM_demo.Rmd')\n")
cat("========================================\n")

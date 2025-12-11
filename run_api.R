#' =============================================================================
#' HMM-REM API Server Startup Script
#' =============================================================================
#' 
#' This script starts the Plumber API server for HMM-REM analysis.
#' 
#' Usage:
#'   Rscript run_api.R
#'   Rscript run_api.R --port 8080
#'   Rscript run_api.R --host 0.0.0.0 --port 8000
#' 
#' =============================================================================

# Parse command line arguments
args <- commandArgs(trailingOnly = TRUE)

# Default settings - use environment variable PORT if available (Railway sets this)
host <- "127.0.0.1"
port <- 8000

# Check for PORT environment variable (Railway deployment)
if (Sys.getenv("PORT") != "") {
  port <- as.integer(Sys.getenv("PORT"))
  cat("Using PORT from environment:", port, "\n")
}

# Parse arguments (command line args override environment variables)
i <- 1
while (i <= length(args)) {
  if (args[i] == "--host" && i < length(args)) {
    host <- args[i + 1]
    i <- i + 2
  } else if (args[i] == "--port" && i < length(args)) {
    port <- as.integer(args[i + 1])
    i <- i + 2
  } else {
    i <- i + 1
  }
}

# Check for required packages
required_packages <- c("plumber", "jsonlite", "base64enc")
missing_packages <- required_packages[!sapply(required_packages, requireNamespace, quietly = TRUE)]

if (length(missing_packages) > 0) {
  cat("Installing missing packages:", paste(missing_packages, collapse = ", "), "\n")
  install.packages(missing_packages, repos = "https://cloud.r-project.org")
}

# Load plumber
library(plumber)

cat("\n")
cat("========================================\n")
cat("HMM-REM API Server\n")
cat("========================================\n")
cat("\n")

# Check if API file exists
api_file <- "api/plumber.R"
if (!file.exists(api_file)) {
  stop(paste("API file not found:", api_file))
}

# Create and run the API
cat("Starting server...\n")
cat(paste("Host:", host, "\n"))
cat(paste("Port:", port, "\n"))
cat("\n")
cat("API Endpoints:\n")
cat("  GET  /health              - Health check\n")
cat("  GET  /statistics          - List available statistics\n")
cat("  POST /fit                 - Fit HMM-REM model\n")
cat("  POST /fit_with_performance- Fit with predictive performance\n")
cat("  POST /plot/states         - Get state plot (PNG)\n")
cat("  POST /plot/states/base64  - Get state plot (base64)\n")
cat("  GET  /example/apollo13    - Run Apollo 13 example\n")
cat("  POST /compare             - Compare different state counts\n")
cat("\n")
cat("Swagger UI available at:\n")
cat(paste0("  http://", host, ":", port, "/__docs__/\n"))
cat("\n")
cat("Press Ctrl+C to stop the server.\n")
cat("========================================\n")
cat("\n")

# Run the API
pr <- plumber::plumb(api_file)
pr$run(host = host, port = port, docs = TRUE)

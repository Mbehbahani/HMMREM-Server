#* =============================================================================
#* HMM-REM API Server
#* =============================================================================
#* 
#* RESTful API for Hidden Markov Model - Relational Event Model analysis.
#* 
#* Run with: plumber::plumb("api/plumber.R")$run(port = 8000)
#* 
#* =============================================================================

library(plumber)
library(jsonlite)

# Source the HMMREM framework (handle both running from root or api/ directory)
hmmrem_path <- "HMMREM.R"
if (!file.exists(hmmrem_path)) {
  hmmrem_path <- "../HMMREM.R"
}
if (!file.exists(hmmrem_path)) {
  stop("Cannot find HMMREM.R. Please run the API from the project root directory.")
}
source(hmmrem_path)

# Load packages at startup
tryCatch({
  load_packages()
  message("HMMREM API initialized successfully.")
}, error = function(e) {
  stop(paste("Failed to load packages:", e$message))
})

#* @apiTitle HMM-REM API
#* @apiDescription API for fitting Hidden Markov Model - Relational Event Models
#* @apiVersion 2.0.0
#* @apiContact list(name = "HMMREM Support", email = "support@example.com")

# ==============================================================================
# HELPER FUNCTIONS
# ==============================================================================

#' Convert results to JSON-serializable format
results_to_json <- function(result) {
  output <- list(
    success = TRUE,
    n_events = nrow(result$events),
    n_actors = length(unique(c(result$events$sender, result$events$receiver))),
    n_states = result$n_states
  )
  
  # HMM results
  if (!is.null(result$hmm)) {
    output$hmm <- list(
      transition_matrix = as.data.frame(result$hmm$transition_matrix),
      step_parameters = as.numeric(result$hmm$step_parameters),
      state_distribution = as.list(table(result$hmm$ordered_states))
    )
  }
  
  # Simple REM results
  if (!is.null(result$rem_simple)) {
    output$rem_simple <- list(
      coefficients = as.data.frame(result$rem_simple$coefficients),
      BIC = result$rem_simple$summary$BIC,
      AIC = result$rem_simple$summary$AIC
    )
  }
  
  # State REM results
  if (!is.null(result$rem_state)) {
    output$rem_state <- list(
      coefficients = as.data.frame(result$rem_state$coefficients),
      BIC = result$rem_state$summary$BIC,
      AIC = result$rem_state$summary$AIC
    )
    
    # Model comparison
    output$model_comparison <- list(
      simple_BIC = result$rem_simple$summary$BIC,
      state_BIC = result$rem_state$summary$BIC,
      BIC_improvement = result$rem_simple$summary$BIC - result$rem_state$summary$BIC,
      state_model_preferred = result$rem_state$summary$BIC < result$rem_simple$summary$BIC
    )
  }
  
  return(output)
}

#' Compute predictive performance metrics
compute_predictive_performance <- function(result, train_ratio = 0.8) {
  events_df <- result$events
  n_total <- nrow(events_df)
  n_train <- floor(n_total * train_ratio)
  n_test <- n_total - n_train
  
  if (n_test < 10) {
    return(list(
      error = "Not enough events for test set. Need at least 10 test events.",
      n_total = n_total,
      n_train = n_train,
      n_test = n_test
    ))
  }
  
  # Split data
  train_data <- events_df[1:n_train, ]
  test_data <- events_df[(n_train + 1):n_total, ]
  
  performance <- list(
    n_train = n_train,
    n_test = n_test,
    train_ratio = train_ratio
  )
  
  # Compute log-likelihood based metrics
  if (!is.null(result$rem_simple)) {
    # Simple model deviance
    simple_deviance <- result$rem_simple$summary$residual.deviance
    simple_null_deviance <- result$rem_simple$summary$null.deviance
    
    performance$simple_model <- list(
      deviance = simple_deviance,
      null_deviance = simple_null_deviance,
      pseudo_r2 = 1 - (simple_deviance / simple_null_deviance),
      BIC = result$rem_simple$summary$BIC,
      AIC = result$rem_simple$summary$AIC
    )
  }
  
  if (!is.null(result$rem_state)) {
    # State model deviance
    state_deviance <- result$rem_state$summary$residual.deviance
    state_null_deviance <- result$rem_state$summary$null.deviance
    
    performance$state_model <- list(
      deviance = state_deviance,
      null_deviance = state_null_deviance,
      pseudo_r2 = 1 - (state_deviance / state_null_deviance),
      BIC = result$rem_state$summary$BIC,
      AIC = result$rem_state$summary$AIC
    )
    
    # Improvement metrics
    performance$improvement <- list(
      deviance_reduction = simple_deviance - state_deviance,
      deviance_reduction_pct = (simple_deviance - state_deviance) / simple_deviance * 100,
      pseudo_r2_improvement = performance$state_model$pseudo_r2 - performance$simple_model$pseudo_r2,
      BIC_improvement = result$rem_simple$summary$BIC - result$rem_state$summary$BIC,
      AIC_improvement = result$rem_simple$summary$AIC - result$rem_state$summary$AIC
    )
  }
  
  return(performance)
}

# ==============================================================================
# API ENDPOINTS
# ==============================================================================

#* Health check endpoint
#* @get /health
function() {
  list(
    status = "healthy",
    timestamp = Sys.time(),
    version = "2.0.0"
  )
}

#* Get available statistics
#* @get /statistics
function() {
  get_available_statistics()
}

#* Fit HMM-REM model
#* @post /fit
#* @param n_states:int Number of hidden states (1 = REM only, >=2 = HMM-REM)
#* @param statistics Character vector of statistics to include
#* @param scaling:str Scaling method (std, prop, none)
#* @param time_col:str Name of time column
#* @param sender_col:str Name of sender column
#* @param receiver_col:str Name of receiver column
#* @serializer json
function(req, 
         n_states = 2, 
         statistics = NULL,
         scaling = "std",
         time_col = "time",
         sender_col = "sender",
         receiver_col = "receiver") {
  
  tryCatch({
    # Parse request body
    body <- jsonlite::fromJSON(req$postBody)
    
    # Extract data
    if (is.null(body$events)) {
      return(list(success = FALSE, error = "Missing 'events' in request body"))
    }
    
    events_data <- as.data.frame(body$events)
    
    # Extract actor attributes if provided
    attr_actors <- NULL
    if (!is.null(body$attr_actors)) {
      attr_actors <- as.data.frame(body$attr_actors)
    }
    
    # Parse statistics
    if (is.null(statistics) && !is.null(body$statistics)) {
      statistics <- body$statistics
    }
    if (is.null(statistics)) {
      statistics <- c("inertia", "reciprocity")
    }
    
    # Override parameters from body if provided
    if (!is.null(body$n_states)) n_states <- body$n_states
    if (!is.null(body$scaling)) scaling <- body$scaling
    if (!is.null(body$time_col)) time_col <- body$time_col
    if (!is.null(body$sender_col)) sender_col <- body$sender_col
    if (!is.null(body$receiver_col)) receiver_col <- body$receiver_col
    
    # Fit model
    result <- fit_hmmrem(
      data = events_data,
      n_states = as.integer(n_states),
      statistics = statistics,
      attr_actors = attr_actors,
      time_col = time_col,
      sender_col = sender_col,
      receiver_col = receiver_col,
      scaling = scaling,
      verbose = FALSE,
      plot_states = FALSE
    )
    
    # Convert to JSON-serializable format
    output <- results_to_json(result)
    
    return(output)
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      error = e$message
    ))
  })
}

#* Fit HMM-REM with predictive performance evaluation
#* @post /fit_with_performance
#* @param n_states:int Number of hidden states
#* @param train_ratio:dbl Training data ratio (0.5-0.95)
#* @serializer json
function(req, 
         n_states = 2,
         train_ratio = 0.8) {
  
  tryCatch({
    # Parse request body
    body <- jsonlite::fromJSON(req$postBody)
    
    if (is.null(body$events)) {
      return(list(success = FALSE, error = "Missing 'events' in request body"))
    }
    
    events_data <- as.data.frame(body$events)
    
    attr_actors <- NULL
    if (!is.null(body$attr_actors)) {
      attr_actors <- as.data.frame(body$attr_actors)
    }
    
    statistics <- body$statistics
    if (is.null(statistics)) {
      statistics <- c("inertia", "reciprocity")
    }
    
    # Override parameters
    if (!is.null(body$n_states)) n_states <- body$n_states
    if (!is.null(body$train_ratio)) train_ratio <- body$train_ratio
    
    time_col <- if (!is.null(body$time_col)) body$time_col else "time"
    sender_col <- if (!is.null(body$sender_col)) body$sender_col else "sender"
    receiver_col <- if (!is.null(body$receiver_col)) body$receiver_col else "receiver"
    scaling <- if (!is.null(body$scaling)) body$scaling else "std"
    
    # Fit model
    result <- fit_hmmrem(
      data = events_data,
      n_states = as.integer(n_states),
      statistics = statistics,
      attr_actors = attr_actors,
      time_col = time_col,
      sender_col = sender_col,
      receiver_col = receiver_col,
      scaling = scaling,
      verbose = FALSE,
      plot_states = FALSE
    )
    
    # Get base results
    output <- results_to_json(result)
    
    # Add predictive performance
    output$predictive_performance <- compute_predictive_performance(
      result, 
      train_ratio = as.numeric(train_ratio)
    )
    
    return(output)
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      error = e$message
    ))
  })
}

#* Get state plot as PNG image
#* @post /plot/states
#* @serializer png list(width = 1200, height = 600)
function(req, n_states = 2) {
  
  tryCatch({
    body <- jsonlite::fromJSON(req$postBody)
    
    if (is.null(body$events)) {
      stop("Missing 'events' in request body")
    }
    
    events_data <- as.data.frame(body$events)
    
    attr_actors <- NULL
    if (!is.null(body$attr_actors)) {
      attr_actors <- as.data.frame(body$attr_actors)
    }
    
    statistics <- body$statistics
    if (is.null(statistics)) {
      statistics <- c("inertia", "reciprocity")
    }
    
    if (!is.null(body$n_states)) n_states <- body$n_states
    
    time_col <- if (!is.null(body$time_col)) body$time_col else "time"
    sender_col <- if (!is.null(body$sender_col)) body$sender_col else "sender"
    receiver_col <- if (!is.null(body$receiver_col)) body$receiver_col else "receiver"
    
    # Fit model with plotting
    result <- fit_hmmrem(
      data = events_data,
      n_states = as.integer(n_states),
      statistics = statistics,
      attr_actors = attr_actors,
      time_col = time_col,
      sender_col = sender_col,
      receiver_col = receiver_col,
      verbose = FALSE,
      plot_states = TRUE
    )
    
    if (!is.null(result$state_plot)) {
      print(result$state_plot)
    } else {
      # Create empty plot with message
      plot.new()
      text(0.5, 0.5, "No state plot available (n_states = 1)", cex = 1.5)
    }
    
  }, error = function(e) {
    plot.new()
    text(0.5, 0.5, paste("Error:", e$message), cex = 1.2, col = "red")
  })
}

#* Get state plot as base64 encoded image
#* @post /plot/states/base64
#* @serializer json
function(req, n_states = 2) {
  
  tryCatch({
    body <- jsonlite::fromJSON(req$postBody)
    
    if (is.null(body$events)) {
      return(list(success = FALSE, error = "Missing 'events' in request body"))
    }
    
    events_data <- as.data.frame(body$events)
    
    attr_actors <- NULL
    if (!is.null(body$attr_actors)) {
      attr_actors <- as.data.frame(body$attr_actors)
    }
    
    statistics <- body$statistics
    if (is.null(statistics)) {
      statistics <- c("inertia", "reciprocity")
    }
    
    if (!is.null(body$n_states)) n_states <- body$n_states
    
    time_col <- if (!is.null(body$time_col)) body$time_col else "time"
    sender_col <- if (!is.null(body$sender_col)) body$sender_col else "sender"
    receiver_col <- if (!is.null(body$receiver_col)) body$receiver_col else "receiver"
    
    # Fit model
    result <- fit_hmmrem(
      data = events_data,
      n_states = as.integer(n_states),
      statistics = statistics,
      attr_actors = attr_actors,
      time_col = time_col,
      sender_col = sender_col,
      receiver_col = receiver_col,
      verbose = FALSE,
      plot_states = TRUE
    )
    
    if (!is.null(result$state_plot)) {
      # Save plot to temp file
      temp_file <- tempfile(fileext = ".png")
      ggplot2::ggsave(temp_file, result$state_plot, width = 12, height = 6, dpi = 100)
      
      # Read and encode
      img_data <- base64enc::base64encode(temp_file)
      file.remove(temp_file)
      
      return(list(
        success = TRUE,
        image_base64 = img_data,
        content_type = "image/png"
      ))
    } else {
      return(list(
        success = TRUE,
        image_base64 = NULL,
        message = "No state plot available (n_states = 1)"
      ))
    }
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      error = e$message
    ))
  })
}

#* Load and analyze Apollo 13 example data
#* @get /example/apollo13
#* @param n_states:int Number of states
#* @param n_events:int Number of events to use (default: 1000)
#* @serializer json
function(n_states = 2, n_events = 1000) {
  
  tryCatch({
    # Load Apollo 13 data
    load("Apollo13_completeData.RData")
    
    # Prepare data
    data <- Merged_ALL_parts_Apollo[1:min(n_events, nrow(Merged_ALL_parts_Apollo)), ]
    
    actors <- sort(unique(c(data$sender1, data$receiver1)))
    attr_actors <- data.frame(
      name = actors,
      time = 0,
      team = ifelse(actors %in% c("CDR", "LMP", "CMP"), "air", "ground"),
      stringsAsFactors = FALSE
    )
    
    # Fit model
    result <- fit_hmmrem(
      data = data,
      n_states = as.integer(n_states),
      statistics = c("rrankSend", "reciprocity", "outdegreeSender"),
      attr_actors = attr_actors,
      time_col = "time",
      sender_col = "sender1",
      receiver_col = "receiver1",
      scaling = "prop",
      verbose = FALSE,
      plot_states = FALSE
    )
    
    output <- results_to_json(result)
    output$data_info <- list(
      dataset = "Apollo 13",
      n_events_used = nrow(data),
      n_events_total = nrow(Merged_ALL_parts_Apollo)
    )
    
    # Add performance metrics
    output$predictive_performance <- compute_predictive_performance(result)
    
    return(output)
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      error = e$message
    ))
  })
}

#* Compare multiple state configurations
#* @post /compare
#* @param max_states:int Maximum number of states to compare (2-5)
#* @serializer json
function(req, max_states = 3) {
  
  tryCatch({
    body <- jsonlite::fromJSON(req$postBody)
    
    if (is.null(body$events)) {
      return(list(success = FALSE, error = "Missing 'events' in request body"))
    }
    
    events_data <- as.data.frame(body$events)
    
    attr_actors <- NULL
    if (!is.null(body$attr_actors)) {
      attr_actors <- as.data.frame(body$attr_actors)
    }
    
    statistics <- body$statistics
    if (is.null(statistics)) {
      statistics <- c("inertia", "reciprocity")
    }
    
    if (!is.null(body$max_states)) max_states <- body$max_states
    max_states <- min(max(2, as.integer(max_states)), 5)
    
    time_col <- if (!is.null(body$time_col)) body$time_col else "time"
    sender_col <- if (!is.null(body$sender_col)) body$sender_col else "sender"
    receiver_col <- if (!is.null(body$receiver_col)) body$receiver_col else "receiver"
    scaling <- if (!is.null(body$scaling)) body$scaling else "std"
    
    # Fit models with different state counts
    comparison <- list()
    
    for (n_states in 1:max_states) {
      result <- fit_hmmrem(
        data = events_data,
        n_states = n_states,
        statistics = statistics,
        attr_actors = attr_actors,
        time_col = time_col,
        sender_col = sender_col,
        receiver_col = receiver_col,
        scaling = scaling,
        verbose = FALSE,
        plot_states = FALSE
      )
      
      model_name <- paste0("states_", n_states)
      
      if (n_states == 1) {
        comparison[[model_name]] <- list(
          n_states = n_states,
          BIC = result$rem_simple$summary$BIC,
          AIC = result$rem_simple$summary$AIC,
          deviance = result$rem_simple$summary$residual.deviance
        )
      } else {
        comparison[[model_name]] <- list(
          n_states = n_states,
          simple_BIC = result$rem_simple$summary$BIC,
          state_BIC = result$rem_state$summary$BIC,
          state_AIC = result$rem_state$summary$AIC,
          state_deviance = result$rem_state$summary$residual.deviance,
          transition_matrix_diagonal = diag(result$hmm$transition_matrix)
        )
      }
    }
    
    # Find best model
    bics <- sapply(comparison, function(x) {
      if (!is.null(x$state_BIC)) x$state_BIC else x$BIC
    })
    best_model <- names(comparison)[which.min(bics)]
    
    return(list(
      success = TRUE,
      comparison = comparison,
      best_model = best_model,
      recommendation = paste("The", best_model, "model has the lowest BIC.")
    ))
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      error = e$message
    ))
  })
}

#' =============================================================================
#' HMMREM: Hidden Markov Model - Relational Event Model
#' =============================================================================
#' 
#' A unified framework for fitting HMM-REM models with flexible number of states
#' and configurable statistics.
#' 
#' @author Mbehbahani
#' @version 2.0.0
#' =============================================================================

# ==============================================================================
# PACKAGE MANAGEMENT
# ==============================================================================

#' Load and check required packages
#' @param packages Character vector of package names
load_packages <- function(packages = NULL) {
  if (is.null(packages)) {
    # Core required packages
    packages <- c(
      "remstats", "remstimate", "remify", "dplyr", "ggplot2", 
      "momentuHMM"
    )
    
    # Optional packages (for extended functionality)
    optional_packages <- c("plotly", "zoo", "fastDummies")
  }
  
  missing_packages <- packages[!sapply(packages, requireNamespace, quietly = TRUE)]
  
  if (length(missing_packages) > 0) {
    stop(paste(
      "The following packages are required but not installed:",
      paste(missing_packages, collapse = ", "),
      "\nInstall them using: install.packages(c('", 
      paste(missing_packages, collapse = "', '"), "'))"
    ))
  }
  
  # Check optional packages
  missing_optional <- optional_packages[!sapply(optional_packages, requireNamespace, quietly = TRUE)]
  if (length(missing_optional) > 0) {
    message(paste(
      "Optional packages not installed (some features may be limited):",
      paste(missing_optional, collapse = ", ")
    ))
  }
  
  for (pkg in packages) {
    suppressPackageStartupMessages(library(pkg, character.only = TRUE))
  }
  
  # Load available optional packages
  for (pkg in setdiff(optional_packages, missing_optional)) {
    suppressPackageStartupMessages(library(pkg, character.only = TRUE))
  }
  
  message("All required packages loaded successfully.")
}

# ==============================================================================
# AVAILABLE STATISTICS REFERENCE
# ==============================================================================

#' Get available REM statistics
#' @return Named list with categories of available statistics
get_available_statistics <- function() {
  list(
    endogenous = c(
      "inertia", "reciprocity", 
      "outdegreeSender", "indegreeSender", 
      "outdegreeReceiver", "indegreeReceiver",
      "totaldegreeSender", "totaldegreeReceiver", 
      "totaldegreeDyad",
      "degreeMax", "degreeMin", "degreeDiff",
      "otp", "itp", "osp", "isp", "sp",
      "psABBA", "psABBY", "psABXA", "psABAY",
      "rrankSend", "rrankReceive"
    ),
    exogenous = c(
      "difference_<varname>",
      "same_<varname>",
      "average_<varname>",
      "minimum_<varname>",
      "maximum_<varname>",
      "tie_<varname>"
    ),
    description = paste(
      "Endogenous statistics capture network dynamics (e.g., reciprocity, inertia).",
      "Exogenous statistics capture actor/dyad attributes (e.g., difference_sex).",
      "Use 'tie_<varname>' for dyadic covariates (requires attr_dyads).",
      sep = "\n"
    )
  )
}

#' Print available statistics in a formatted way
print_available_statistics <- function() {
  stats <- get_available_statistics()
  
  cat("\n========================================\n")
  cat("AVAILABLE REM STATISTICS\n")
  cat("========================================\n\n")
  
  cat("ENDOGENOUS STATISTICS:\n")
  cat("----------------------\n")
  cat(paste(" -", stats$endogenous, collapse = "\n"), "\n\n")
  
  cat("EXOGENOUS STATISTICS:\n")
  cat("---------------------\n")
  cat(paste(" -", stats$exogenous, collapse = "\n"), "\n\n")
  
  cat("NOTES:\n")
  cat("------\n")
  cat(stats$description, "\n\n")
}

# ==============================================================================
# DATA VALIDATION AND PREPARATION
# ==============================================================================

#' Validate and prepare event data
#' 
#' @param data Data frame with event data
#' @param time_col Name of time column (default: "time")
#' @param sender_col Name of sender column (default: "sender")
#' @param receiver_col Name of receiver column (default: "receiver")
#' @return Validated and standardized data frame
validate_event_data <- function(data, 
                                 time_col = "time",
                                 sender_col = "sender", 
                                 receiver_col = "receiver") {
  
  # Check required columns exist
  required_cols <- c(time_col, sender_col, receiver_col)
  missing_cols <- required_cols[!required_cols %in% colnames(data)]
  
  if (length(missing_cols) > 0) {
    stop(paste(
      "Missing required columns:", 
      paste(missing_cols, collapse = ", "),
      "\nAvailable columns:", 
      paste(colnames(data), collapse = ", ")
    ))
  }
  
  # Standardize column names
  data_std <- data.frame(
    time = data[[time_col]],
    sender = as.character(data[[sender_col]]),
    receiver = as.character(data[[receiver_col]]),
    stringsAsFactors = FALSE
  )
  
  # Add any additional columns from original data
  other_cols <- setdiff(colnames(data), required_cols)
  for (col in other_cols) {
    data_std[[col]] <- data[[col]]
  }
  
  # Remove NA rows
  na_count <- sum(!complete.cases(data_std[, c("time", "sender", "receiver")]))
  if (na_count > 0) {
    warning(paste(na_count, "rows with NA values removed."))
    data_std <- na.omit(data_std)
  }
  
  # Check time type and warn if ordinal
  time_values <- data_std$time
  if (is.factor(time_values) || is.character(time_values)) {
    warning(paste(
      "\n========================================",
      "WARNING: TIME APPEARS TO BE ORDINAL/CATEGORICAL",
      "========================================",
      "The HMM component relies on time differences (delta t) to identify",
      "hidden states based on event frequency patterns.",
      "",
      "For ordinal time data, the standard HMM approach may not work correctly.",
      "A modified algorithm is required where HMM decisions are based on",
      "specified covariates rather than time intervals.",
      "",
      "Consider:",
      "  1. Converting time to numeric if possible",
      "  2. Using n_states = 1 to skip HMM and fit REM only",
      "  3. Implementing covariate-based state detection",
      "========================================",
      sep = "\n"
    ))
  }
  
  # Check if time is strictly increasing
  if (is.numeric(time_values)) {
    if (any(diff(time_values) < 0)) {
      warning("Time values are not monotonically increasing. Sorting by time.")
      data_std <- data_std[order(data_std$time), ]
    }
  }
  
  # Sort by time
  data_std <- data_std[order(data_std$time), ]
  rownames(data_std) <- NULL
  
  message(paste(
    "Event data validated:",
    nrow(data_std), "events,",
    length(unique(c(data_std$sender, data_std$receiver))), "unique actors"
  ))
  
  return(data_std)
}

#' Validate actor attributes
#' 
#' @param attr_actors Data frame with actor attributes
#' @param events_df Validated events data frame
#' @return Validated actor attributes data frame
validate_actor_attributes <- function(attr_actors, events_df) {
  if (is.null(attr_actors)) {
    # Create minimal actor attributes if not provided
    actors <- sort(unique(c(events_df$sender, events_df$receiver)))
    attr_actors <- data.frame(
      name = actors,
      time = 0,
      stringsAsFactors = FALSE
    )
    message("No actor attributes provided. Created minimal attribute table.")
    return(attr_actors)
  }
  
  # Check for required 'name' column
  if (!"name" %in% colnames(attr_actors)) {
    # Try to find an ID column
    id_cols <- c("id", "actor", "ID", "Actor", "name")
    found_col <- id_cols[id_cols %in% colnames(attr_actors)][1]
    
    if (is.na(found_col)) {
      stop("Actor attributes must have a 'name' column identifying actors.")
    }
    
    colnames(attr_actors)[colnames(attr_actors) == found_col] <- "name"
    message(paste("Renamed column", found_col, "to 'name'."))
  }
  
  # Check all actors in events are in attributes
  all_actors <- unique(c(events_df$sender, events_df$receiver))
  missing_actors <- all_actors[!all_actors %in% as.character(attr_actors$name)]
  
  if (length(missing_actors) > 0) {
    warning(paste(
      length(missing_actors), "actors in events not found in attributes:",
      paste(head(missing_actors, 5), collapse = ", "),
      if(length(missing_actors) > 5) paste("... and", length(missing_actors) - 5, "more")
    ))
  }
  
  # Add time column if missing (required by remstats)
  if (!"time" %in% colnames(attr_actors)) {
    attr_actors$time <- 0
    message("Added 'time' column with value 0 to actor attributes.")
  }
  
  return(attr_actors)
}

# ==============================================================================
# TIME DIFFERENCE COMPUTATION
# ==============================================================================

#' Compute adjusted time differences for HMM
#' 
#' @param events_df Events data frame with 'time' column
#' @return Events data frame with 'time_diff' column added
compute_time_differences <- function(events_df) {
  time_differences <- diff(events_df$time)
  
  # Handle zero or negative differences by using absolute values
  adjusted_differences <- abs(time_differences)
  
  # Find minimum positive difference to use as fallback
  positive_diffs <- adjusted_differences[adjusted_differences > 0]
  if (length(positive_diffs) == 0) {
    # All differences are zero - use 1 as default
    fallback_value <- 1
    warning("No positive time differences found. Using 1 as default inter-event time.")
  } else {
    fallback_value <- min(positive_diffs)
  }
  
  # Replace zero values with fallback
  adjusted_differences[adjusted_differences <= 0] <- fallback_value
  
  # Ensure all values are positive (for exponential distribution)
  adjusted_differences <- pmax(adjusted_differences, fallback_value / 10)
  
  # First event: use the median time difference (not the absolute time!)
  first_value <- median(adjusted_differences)
  events_df$time_diff <- c(first_value, adjusted_differences)
  
  return(events_df)
}

# ==============================================================================
# HMM FITTING
# ==============================================================================

#' Fit Hidden Markov Model on time differences
#' 
#' @param events_df Events data frame with 'time_diff' column
#' @param n_states Number of hidden states (must be >= 2)
#' @param distribution Distribution for step lengths (default: "exp")
#' @param initial_params Initial parameters for optimization (optional)
#' @param verbose Print fitting progress
#' @return List with HMM fit results and state predictions
fit_hmm <- function(events_df, 
                    n_states = 2, 
                    distribution = "exp",
                    initial_params = NULL,
                    verbose = TRUE) {
  
  if (n_states < 2) {
    stop("HMM requires at least 2 states. Use n_states = 1 to skip HMM.")
  }
  
  if (!"time_diff" %in% colnames(events_df)) {
    events_df <- compute_time_differences(events_df)
  }
  
  # Prepare data for momentuHMM
  hmm_data <- data.frame(
    ID = rep("a", nrow(events_df)),
    step = events_df$time_diff,
    angle = NA
  )
  
  hmm_data <- momentuHMM::prepData(data = hmm_data, coordNames = NULL)
  
  # Set distribution
  dist <- list(step = distribution)
  
  # Set initial parameters if not provided
  if (is.null(initial_params)) {
    # Use quantiles of time differences as initial rate parameters
    quantiles <- quantile(events_df$time_diff, probs = seq(0, 1, length.out = n_states + 2))
    initial_params <- list(step = 1 / quantiles[2:(n_states + 1)])
    initial_params$step[is.infinite(initial_params$step)] <- 1
  }
  
  if (verbose) {
    message(paste("Fitting", n_states, "-state HMM with", distribution, "distribution..."))
  }
  
  # Fit HMM
  hmm_fit <- tryCatch({
    momentuHMM::fitHMM(
      data = hmm_data,
      nbStates = n_states,
      dist = dist,
      Par0 = initial_params,
      formula = ~1
    )
  }, error = function(e) {
    stop(paste("HMM fitting failed:", e$message))
  })
  
  # Get predicted states using Viterbi algorithm
  predicted_states <- momentuHMM::viterbi(hmm_fit)
  
  # Order states by mean time difference (low to high activity)
  means_by_state <- aggregate(
    time_diff ~ state, 
    data = data.frame(time_diff = events_df$time_diff, state = predicted_states),
    FUN = mean
  )
  state_order <- order(means_by_state$time_diff, decreasing = TRUE)
  
  # Create state mapping (1 = lowest activity, n = highest activity)
  state_mapping <- setNames(seq_along(state_order), state_order)
  ordered_states <- state_mapping[as.character(predicted_states)]
  
  if (verbose) {
    message("HMM fitting complete.")
    message(paste("State distribution:", paste(table(ordered_states), collapse = ", ")))
    message(paste("Transition matrix diagonal:", 
                  paste(round(diag(hmm_fit$mle$gamma), 3), collapse = ", ")))
  }
  
  return(list(
    fit = hmm_fit,
    predicted_states = predicted_states,
    ordered_states = ordered_states,
    state_order = state_order,
    transition_matrix = hmm_fit$mle$gamma,
    step_parameters = hmm_fit$mle$step
  ))
}

# ==============================================================================
# REM STATISTICS FORMULA BUILDER
# ==============================================================================

#' Build REM statistics formula from configuration
#' 
#' @param statistics Character vector of statistic names
#' @param attr_actors Actor attributes data frame
#' @param attr_dyads Named list of dyadic attribute matrices (optional)
#' @param scaling Scaling method ("std", "prop", "none")
#' @param state_columns Named list of state indicator columns to include
#' @param interactions List of interaction specifications
#' @return Formula object for remstats
build_rem_formula <- function(statistics,
                               attr_actors = NULL,
                               attr_dyads = NULL,
                               scaling = "std",
                               state_columns = NULL,
                               interactions = NULL) {
  
  formula_parts <- c("1")  # Intercept
  
  # Available endogenous statistics
  endogenous_stats <- c(
    "inertia", "reciprocity",
    "outdegreeSender", "indegreeSender",
    "outdegreeReceiver", "indegreeReceiver",
    "totaldegreeSender", "totaldegreeReceiver",
    "totaldegreeDyad",
    "degreeMax", "degreeMin", "degreeDiff",
    "otp", "itp", "osp", "isp", "sp",
    "psABBA", "psABBY", "psABXA", "psABAY",
    "rrankSend", "rrankReceive"
  )
  
  # Statistics that support scaling
  scalable_stats <- c(
    "inertia", "reciprocity",
    "outdegreeSender", "indegreeSender",
    "outdegreeReceiver", "indegreeReceiver",
    "totaldegreeSender", "totaldegreeReceiver",
    "totaldegreeDyad", "degreeMax", "degreeMin", "degreeDiff"
  )
  
  for (stat in statistics) {
    # Check if it's a difference/same/average/etc. statistic
    if (grepl("^(difference|same|average|minimum|maximum)_", stat)) {
      parts <- strsplit(stat, "_")[[1]]
      func_name <- parts[1]
      var_name <- paste(parts[-1], collapse = "_")
      
      if (!is.null(attr_actors) && var_name %in% colnames(attr_actors)) {
        formula_parts <- c(formula_parts, 
                          sprintf('%s("%s", scaling = "%s")', func_name, var_name, scaling))
      } else {
        warning(paste("Variable", var_name, "not found in actor attributes. Skipping", stat))
      }
      
    } else if (grepl("^tie_", stat)) {
      # Dyadic tie statistic
      var_name <- sub("^tie_", "", stat)
      if (!is.null(attr_dyads) && var_name %in% names(attr_dyads)) {
        formula_parts <- c(formula_parts,
                          sprintf('tie(variable = "%s", attr_dyads = attr_dyads$%s)', 
                                  var_name, var_name))
      } else {
        warning(paste("Dyadic variable", var_name, "not found. Skipping", stat))
      }
      
    } else if (stat %in% endogenous_stats) {
      # Endogenous statistic
      if (stat %in% scalable_stats && scaling != "none") {
        formula_parts <- c(formula_parts, sprintf('%s(scaling = "%s")', stat, scaling))
      } else {
        formula_parts <- c(formula_parts, paste0(stat, "()"))
      }
      
    } else {
      warning(paste("Unknown statistic:", stat, ". Skipping."))
    }
  }
  
  # Add state columns as event effects
  if (!is.null(state_columns)) {
    for (state_name in names(state_columns)) {
      col_expr <- state_columns[[state_name]]
      formula_parts <- c(formula_parts,
                        sprintf('event(x = %s, "%s")', col_expr, state_name))
    }
  }
  
  # Build formula string
  formula_str <- paste("~", paste(formula_parts, collapse = " + "))
  
  return(formula_str)
}

#' Parse formula string to formula object in correct environment
#' @param formula_str Formula string
#' @param env Environment containing required objects
#' @return Formula object
parse_formula_in_env <- function(formula_str, env = parent.frame()) {
  eval(parse(text = formula_str), envir = env)
}

# ==============================================================================
# REM FITTING
# ==============================================================================

#' Fit Relational Event Model
#' 
#' @param events_df Events data frame
#' @param statistics Character vector of statistics to include
#' @param attr_actors Actor attributes data frame
#' @param attr_dyads Named list of dyadic attribute matrices (optional)
#' @param scaling Scaling method ("std", "prop", "none")
#' @param model REM model type ("tie" or "actor")
#' @param method Estimation method ("MLE" or "GDADAMAX")
#' @param include_states Whether to include HMM state predictors
#' @param state_vectors Named list of actual state indicator vectors
#' @param verbose Print fitting progress
#' @return List with REM fit results
fit_rem <- function(events_df,
                    statistics,
                    attr_actors,
                    attr_dyads = NULL,
                    scaling = "std",
                    model = "tie",
                    method = "MLE",
                    include_states = FALSE,
                    state_vectors = NULL,
                    verbose = TRUE) {
  
  if (verbose) {
    message("Preparing REM statistics...")
  }
  
  # Build base formula (without state effects)
  formula_str <- build_rem_formula(
    statistics = statistics,
    attr_actors = attr_actors,
    attr_dyads = attr_dyads,
    scaling = scaling,
    state_columns = NULL  # We'll add state effects separately
  )
  
  if (verbose) {
    message(paste("Base formula:", formula_str))
  }
  
  # Create remify object
  reh <- remify::remify(
    edgelist = events_df,
    model = model,
    actors = attr_actors$name,
    directed = TRUE,
    origin = 0
  )
  
  # Track variables assigned to global environment for cleanup
  global_vars_to_clean <- character(0)
  
  # If including state effects, add event() terms
  if (include_states && !is.null(state_vectors) && length(state_vectors) > 0) {
    # Add state event terms to formula
    state_terms <- character(0)
    for (state_name in names(state_vectors)) {
      # Create a unique variable name to avoid conflicts
      var_name <- paste0(".hmmrem_state_", state_name, "_", as.integer(Sys.time()))
      
      # Assign to global environment (remstats requires this)
      assign(var_name, state_vectors[[state_name]], envir = globalenv())
      global_vars_to_clean <- c(global_vars_to_clean, var_name)
      
      state_terms <- c(state_terms, sprintf('event(x = %s, "%s")', var_name, state_name))
    }
    
    # Append to formula
    formula_str <- paste(formula_str, "+", paste(state_terms, collapse = " + "))
    
    if (verbose) {
      message(paste("Full formula:", formula_str))
    }
  }
  
  # Also assign attr_dyads to global if needed
  if (!is.null(attr_dyads)) {
    assign(".hmmrem_attr_dyads", attr_dyads, envir = globalenv())
    global_vars_to_clean <- c(global_vars_to_clean, ".hmmrem_attr_dyads")
  }
  
  # Parse formula
  stats_formula <- eval(parse(text = formula_str))
  
  # Compute statistics with error handling
  out <- tryCatch({
    remstats::remstats(
      reh = reh,
      tie_effects = stats_formula,
      attr_actors = attr_actors
    )
  }, error = function(e) {
    # Clean up global variables before re-throwing error
    for (var in global_vars_to_clean) {
      if (exists(var, envir = globalenv())) {
        rm(list = var, envir = globalenv())
      }
    }
    stop(e)
  })
  
  if (verbose) {
    message("Fitting REM...")
  }
  
  # Fit REM
  fit <- remstimate::remstimate(
    reh = reh,
    stats = out,
    method = method
  )
  
  fit_summary <- summary(fit)
  
  # Clean up global variables
  for (var in global_vars_to_clean) {
    if (exists(var, envir = globalenv())) {
      rm(list = var, envir = globalenv())
    }
  }
  
  if (verbose) {
    message("REM fitting complete.")
    message(paste("BIC:", round(fit_summary$BIC, 2)))
  }
  
  return(list(
    fit = fit,
    summary = fit_summary,
    reh = reh,
    stats = out,
    formula = formula_str,
    coefficients = fit_summary$coefsTab
  ))
}

# ==============================================================================
# STATE INDICATOR COLUMNS
# ==============================================================================

#' Create state indicator columns for REM
#' 
#' @param events_df Events data frame
#' @param ordered_states Vector of ordered state assignments
#' @param n_states Number of states
#' @return Events data frame with state indicator columns
create_state_columns <- function(events_df, ordered_states, n_states) {
  # Create binary indicators for states 2 through n_states
  # (state 1 is the reference category)
  for (s in 2:n_states) {
    col_name <- paste0("state_", s)
    events_df[[col_name]] <- as.numeric(ordered_states == s)
  }
  
  return(events_df)
}

# ==============================================================================
# VISUALIZATION
# ==============================================================================

#' Create HMM state visualization
#' 
#' @param events_df Events data frame with state predictions
#' @param ordered_states Vector of ordered state assignments
#' @param n_states Number of states
#' @param max_events Maximum number of events to plot (for large datasets)
#' @return ggplot object
plot_hmm_states <- function(events_df, 
                            ordered_states, 
                            n_states,
                            max_events = 5000) {
  
  # Prepare data for plotting
  plot_df <- events_df
  plot_df$row_index <- seq_len(nrow(plot_df))
  plot_df$state <- ordered_states
  
  # Limit events for large datasets
  if (nrow(plot_df) > max_events) {
    plot_df <- plot_df[1:max_events, ]
    message(paste("Plotting first", max_events, "events for visualization."))
  }
  
  # Create segment data for rectangles
  plot_df$segment_id <- cumsum(c(TRUE, diff(plot_df$state) != 0))
  
  rects <- plot_df %>%
    dplyr::group_by(segment_id, state) %>%
    dplyr::summarize(
      start = min(row_index), 
      end = max(row_index) + 1, 
      .groups = 'drop'
    )
  
  # Create state labels
  state_labels <- c("Low", "Medium", "High", "Very High", "Extreme")
  if (n_states <= 5) {
    rects$state_label <- state_labels[rects$state]
  } else {
    rects$state_label <- paste("State", rects$state)
  }
  
  # Color palette
  colors <- c(
    "Low" = "#5DADE2",      # Blue
    "Medium" = "#90EE90",   # Light green
    "High" = "#FFC0CB",     # Pink
    "Very High" = "#FFB347", # Orange
    "Extreme" = "#FF6B6B"   # Red
  )
  
  if (n_states > 5) {
    colors <- setNames(
      colorRampPalette(c("#5DADE2", "#FFC0CB"))(n_states),
      paste("State", 1:n_states)
    )
  }
  
  # Create plot
  p <- ggplot2::ggplot() +
    ggplot2::geom_rect(
      data = rects,
      ggplot2::aes(xmin = start, xmax = end, ymin = -Inf, ymax = Inf, fill = state_label),
      alpha = 0.8
    ) +
    ggplot2::scale_fill_manual(
      values = colors,
      name = "Activity Level"
    ) +
    ggplot2::geom_line(
      data = plot_df,
      ggplot2::aes(x = row_index, y = time_diff),
      linewidth = 0.3
    ) +
    ggplot2::labs(
      x = "Event Index",
      y = "Inter-event Time (Δt)",
      title = paste(n_states, "-State HMM Segmentation", sep = "")
    ) +
    ggplot2::theme_minimal() +
    ggplot2::theme(
      legend.position = "bottom",
      panel.border = ggplot2::element_rect(colour = "#00000080", fill = NA, linewidth = 1),
      text = ggplot2::element_text(size = 12),
      axis.title = ggplot2::element_text(size = 14),
      axis.text = ggplot2::element_text(size = 10),
      legend.text = ggplot2::element_text(size = 10),
      plot.title = ggplot2::element_text(size = 16, hjust = 0.5)
    )
  
  return(p)
}

# ==============================================================================
# MAIN HMMREM FUNCTION
# ==============================================================================

#' Fit HMM-REM Model
#' 
#' Main function to fit a Hidden Markov Model - Relational Event Model.
#' 
#' @param data Data frame with event data
#' @param n_states Number of hidden states (1 = REM only, >=2 = HMM-REM)
#' @param statistics Character vector of REM statistics to include
#' @param attr_actors Actor attributes data frame (optional)
#' @param attr_dyads Named list of dyadic attribute matrices (optional)
#' @param time_col Name of time column
#' @param sender_col Name of sender column
#' @param receiver_col Name of receiver column
#' @param scaling Scaling method for statistics ("std", "prop", "none")
#' @param hmm_distribution Distribution for HMM ("exp", "gamma", "weibull")
#' @param rem_method Estimation method for REM ("MLE", "GDADAMAX")
#' @param fit_interaction Whether to fit interaction model (states x statistics)
#' @param verbose Print progress messages
#' @param plot_states Whether to create state visualization plot
#' 
#' @return List with HMM results, REM results, and combined analysis
#' 
#' @examples
#' # Load data
#' load("Apollo13_completeData.RData")
#' 
#' # Define statistics
#' stats <- c("inertia", "reciprocity", "outdegreeSender", "rrankSend")
#' 
#' # Fit 2-state HMM-REM
#' result <- fit_hmmrem(
#'   data = Merged_ALL_parts_Apollo,
#'   n_states = 2,
#'   statistics = stats,
#'   time_col = "time",
#'   sender_col = "sender1",
#'   receiver_col = "receiver1"
#' )
#' 
#' @export
fit_hmmrem <- function(data,
                       n_states = 2,
                       statistics = c("inertia", "reciprocity"),
                       attr_actors = NULL,
                       attr_dyads = NULL,
                       time_col = "time",
                       sender_col = "sender",
                       receiver_col = "receiver",
                       scaling = "std",
                       hmm_distribution = "exp",
                       rem_method = "MLE",
                       fit_interaction = TRUE,
                       verbose = TRUE,
                       plot_states = TRUE) {
  
  # ============================================================================
  # INITIALIZATION
  # ============================================================================
  
  if (verbose) {
    message("\n========================================")
    message("HMM-REM ANALYSIS")
    message("========================================\n")
  }
  
  # Validate parameters
  if (!is.numeric(n_states) || n_states < 1) {
    stop("n_states must be a positive integer.")
  }
  
  if (length(statistics) == 0) {
    stop("At least one statistic must be specified.")
  }
  
  # ============================================================================
  # DATA PREPARATION
  # ============================================================================
  
  if (verbose) message("Step 1: Validating and preparing data...")
  
  # Validate event data
  events_df <- validate_event_data(
    data = data,
    time_col = time_col,
    sender_col = sender_col,
    receiver_col = receiver_col
  )
  
  # Validate actor attributes
  attr_actors <- validate_actor_attributes(attr_actors, events_df)
  
  # Compute time differences
  events_df <- compute_time_differences(events_df)
  
  # ============================================================================
  # HMM FITTING (if n_states >= 2)
  # ============================================================================
  
  hmm_result <- NULL
  ordered_states <- rep(1, nrow(events_df))  # Default: all same state
  state_plot <- NULL
  
  if (n_states >= 2) {
    if (verbose) message(paste("\nStep 2: Fitting", n_states, "-state HMM..."))
    
    hmm_result <- fit_hmm(
      events_df = events_df,
      n_states = n_states,
      distribution = hmm_distribution,
      verbose = verbose
    )
    
    ordered_states <- hmm_result$ordered_states
    
    # Create state indicator columns
    events_df <- create_state_columns(events_df, ordered_states, n_states)
    
    # Create visualization
    if (plot_states) {
      state_plot <- plot_hmm_states(events_df, ordered_states, n_states)
      if (verbose) message("State visualization created.")
    }
    
  } else {
    if (verbose) {
      message("\nStep 2: Skipping HMM (n_states = 1)")
      message("         Fitting REM only...")
    }
  }
  
  # ============================================================================
  # REM FITTING
  # ============================================================================
  
  if (verbose) message(paste("\nStep 3: Fitting REM models..."))
  
  results <- list(
    events = events_df,
    attr_actors = attr_actors,
    attr_dyads = attr_dyads,
    n_states = n_states,
    hmm = hmm_result,
    state_plot = state_plot
  )
  
  # --- Model 1: Simple REM (no state effects) ---
  if (verbose) message("  - Fitting simple REM (no state effects)...")
  
  rem_simple <- fit_rem(
    events_df = events_df,
    statistics = statistics,
    attr_actors = attr_actors,
    attr_dyads = attr_dyads,
    scaling = scaling,
    method = rem_method,
    include_states = FALSE,
    verbose = FALSE
  )
  
  results$rem_simple <- rem_simple
  
  if (verbose) {
    message(paste("    BIC:", round(rem_simple$summary$BIC, 2)))
  }
  
  # --- Model 2: REM with State Effects (if n_states >= 2) ---
  if (n_states >= 2) {
    if (verbose) message("  - Fitting REM with state effects...")
    
    # Build state vectors (actual data, not column expressions)
    state_vectors <- list()
    for (s in 2:n_states) {
      col_name <- paste0("state_", s)
      if (col_name %in% colnames(events_df)) {
        state_vectors[[paste0("State", s)]] <- events_df[[col_name]]
      }
    }
    
    rem_state <- fit_rem(
      events_df = events_df,
      statistics = statistics,
      attr_actors = attr_actors,
      attr_dyads = attr_dyads,
      scaling = scaling,
      method = rem_method,
      include_states = TRUE,
      state_vectors = state_vectors,
      verbose = FALSE
    )
    
    results$rem_state <- rem_state
    
    if (verbose) {
      message(paste("    BIC:", round(rem_state$summary$BIC, 2)))
    }
    
    # --- Model 3: REM with Interaction Effects ---
    if (fit_interaction) {
      if (verbose) message("  - Fitting REM with interaction effects...")
      
      # Note: Interaction model requires custom formula building
      # For now, store flag for user to implement custom interactions
      results$fit_interaction_requested <- TRUE
      
      if (verbose) {
        message("    (Interaction model requires custom formula specification)")
      }
    }
  }
  
  # ============================================================================
  # SUMMARY
  # ============================================================================
  
  if (verbose) {
    message("\n========================================")
    message("ANALYSIS COMPLETE")
    message("========================================\n")
    
    message("Summary:")
    message(paste("  - Number of events:", nrow(events_df)))
    message(paste("  - Number of actors:", length(unique(c(events_df$sender, events_df$receiver)))))
    message(paste("  - Number of states:", n_states))
    message(paste("  - Statistics used:", paste(statistics, collapse = ", ")))
    
    if (n_states >= 2) {
      message(paste("\nHMM Results:"))
      message(paste("  - State distribution:", 
                    paste(names(table(ordered_states)), "=", table(ordered_states), collapse = ", ")))
    }
    
    message(paste("\nREM Results:"))
    message(paste("  - Simple model BIC:", round(rem_simple$summary$BIC, 2)))
    if (n_states >= 2) {
      message(paste("  - State model BIC:", round(rem_state$summary$BIC, 2)))
    }
    
    message("\n")
  }
  
  class(results) <- c("hmmrem", "list")
  return(results)
}

# ==============================================================================
# PRINT AND SUMMARY METHODS
# ==============================================================================

#' Print method for hmmrem objects
#' @export
print.hmmrem <- function(x, ...) {
  cat("\nHMM-REM Analysis Results\n")
  cat("========================\n\n")
  
  cat("Data:\n")
  cat(paste("  Events:", nrow(x$events), "\n"))
  cat(paste("  Actors:", length(unique(c(x$events$sender, x$events$receiver))), "\n"))
  cat(paste("  States:", x$n_states, "\n\n"))
  
  if (x$n_states >= 2 && !is.null(x$hmm)) {
    cat("HMM Transition Matrix:\n")
    print(round(x$hmm$transition_matrix, 3))
    cat("\n")
  }
  
  cat("Simple REM Coefficients:\n")
  print(x$rem_simple$coefficients)
  
  if (x$n_states >= 2 && !is.null(x$rem_state)) {
    cat("\nState REM Coefficients:\n")
    print(x$rem_state$coefficients)
  }
  
  invisible(x)
}

#' Summary method for hmmrem objects
#' @export
summary.hmmrem <- function(object, ...) {
  print(object)
  
  cat("\nModel Comparison (BIC):\n")
  cat(paste("  Simple REM:", round(object$rem_simple$summary$BIC, 2), "\n"))
  
  if (object$n_states >= 2 && !is.null(object$rem_state)) {
    cat(paste("  State REM: ", round(object$rem_state$summary$BIC, 2), "\n"))
    
    bic_diff <- object$rem_simple$summary$BIC - object$rem_state$summary$BIC
    if (bic_diff > 0) {
      cat(paste("\n  State model preferred (ΔBIC =", round(bic_diff, 2), ")\n"))
    } else {
      cat(paste("\n  Simple model preferred (ΔBIC =", round(abs(bic_diff), 2), ")\n"))
    }
  }
  
  invisible(object)
}

# ==============================================================================
# CONVENIENCE FUNCTIONS
# ==============================================================================

#' Quick fit with default settings
#' @export
quick_hmmrem <- function(data, n_states = 2, ...) {
  fit_hmmrem(
    data = data,
    n_states = n_states,
    statistics = c("inertia", "reciprocity", "outdegreeSender", "indegreeReceiver"),
    ...
  )
}

#' Create dyadic tie matrix from actor attributes
#' 
#' @param var1 First variable (vector)
#' @param var2 Second variable (vector)
#' @param actors Actor names
#' @return Matrix of dyadic ties
#' @export
create_tie_matrix <- function(var1, var2, actors) {
  x <- var1 %*% t(var2)
  rownames(x) <- colnames(x) <- actors
  x
}

# ==============================================================================
# EXAMPLE USAGE
# ==============================================================================

#' Run example with Apollo 13 data
#' @export
run_apollo_example <- function() {
  message("Running Apollo 13 example...")
  
  # Load packages
  load_packages()
  
  # Load data
  load("Apollo13_completeData.RData")
  
  # Prepare actor info
  data <- Merged_ALL_parts_Apollo
  actors <- sort(unique(c(data$sender1, data$receiver1)))
  
  attr_actors <- data.frame(
    name = actors,
    time = 0,
    team = ifelse(actors %in% c("CDR", "LMP", "CMP"), "air", "ground"),
    stringsAsFactors = FALSE
  )
  
  # Define statistics
  stats <- c(
    "rrankSend", 
    "reciprocity", 
    "outdegreeSender",
    "psABBA", "psABBY", "psABXA", "psABAY"
  )
  
  # Fit 2-state model
  result <- fit_hmmrem(
    data = data,
    n_states = 2,
    statistics = stats,
    attr_actors = attr_actors,
    time_col = "time",
    sender_col = "sender1",
    receiver_col = "receiver1",
    scaling = "prop",
    verbose = TRUE,
    plot_states = TRUE
  )
  
  return(result)
}

# Use R base image
FROM r-base:4.3.2

# Set working directory
WORKDIR /app

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libgit2-dev \
    libfontconfig1-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libfreetype6-dev \
    libpng-dev \
    libtiff5-dev \
    libjpeg-dev \
    && rm -rf /var/lib/apt/lists/*

# Copy DESCRIPTION file first to leverage Docker cache
COPY DESCRIPTION .

# Install R package dependencies
RUN Rscript -e "install.packages('remotes', repos='https://cloud.r-project.org')" && \
    Rscript -e "remotes::install_deps(dependencies = TRUE, repos='https://cloud.r-project.org')"

# Copy the rest of the application
COPY . .

# Expose port (Railway will set PORT environment variable)
EXPOSE 8000

# Start the API server
# Railway provides PORT environment variable, we'll use it
CMD ["sh", "-c", "Rscript run_api.R --host 0.0.0.0 --port ${PORT:-8000}"]

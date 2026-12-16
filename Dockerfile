ARG R_VERSION=4.4.1
FROM rocker/r-ver:${R_VERSION}

LABEL org.opencontainers.image.source="https://github.com/sondreskarsten/tidybrreg"
LABEL org.opencontainers.image.description="CI test image for tidybrreg R package"

# System dependencies for arrow, igraph/tidygraph, httr2/curl, SSL
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    libcurl4-openssl-dev \
    libssl-dev \
    libglpk-dev \
    libxml2-dev \
    libgmp3-dev \
    cmake \
    git \
    && update-ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install pak for fast dependency resolution
RUN Rscript -e 'install.packages("pak", repos = sprintf( \
      "https://r-lib.github.io/p/pak/stable/%s/%s/%s", \
      .Platform$pkgType, R.Version()$os, R.Version()$arch))'

WORKDIR /tidybrreg

# Copy the three DESCRIPTIONs first — these layers cache until deps change
COPY DESCRIPTION .
COPY tidybrregpanel/DESCRIPTION ./tidybrregpanel/DESCRIPTION
COPY tidybrregmcp/DESCRIPTION ./tidybrregmcp/DESCRIPTION

# Resolve external dependencies only. The core is local, so remove it from
# the cached manifests before pak resolves the companions. COPY below
# restores the original manifests before installation and version checks.
RUN Rscript -e '\
  pak::local_install_deps(".", dependencies = TRUE); \
  pak::pkg_install("desc"); \
  for (pkg in c("tidybrregpanel", "tidybrregmcp")) { \
    desc::desc_del_dep("tidybrreg", file = file.path(pkg, "DESCRIPTION")); \
    pak::local_install_deps(pkg, dependencies = TRUE) \
  }'

# Install CI tooling
RUN Rscript -e 'pak::pkg_install(c("rcmdcheck", "covr"))'

# Copy full package source
COPY . .

# Install the core, then the companions against it
RUN Rscript -e 'pak::local_install(dependencies = FALSE)' \
 && R CMD INSTALL --no-docs tidybrregpanel \
 && R CMD INSTALL --no-docs tidybrregmcp

CMD ["Rscript", "-e", "testthat::test_local(reporter = 'summary')"]

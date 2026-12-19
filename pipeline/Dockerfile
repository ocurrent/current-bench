FROM ocaml/opam:debian-13-ocaml-4.14@sha256:e18baac4bace4f2c6eeb1707b56dbc128c089f565cd6ccfb5d5c85fff4ce853b AS build

RUN sudo apt-get update && \
    sudo apt-get install -qq -yy \
    pkg-config \
    m4 \
    libssl-dev \
    libsqlite3-dev \
    libpq-dev \
    libgmp-dev \
    libffi-dev \
    libev-dev \
    libcapnp-dev \
    graphviz \
    capnproto

RUN sudo ln -f /usr/bin/opam-2.6 /usr/bin/opam && opam init --reinit -ni

RUN cd ~/opam-repository && git fetch -q origin master && git reset --hard 08d943b95c22c7b9adc3cb42edda01021aaa7faa && opam update

WORKDIR /mnt/project

# Build dependencies.
COPY --chown=opam:opam pipeline/pipeline.opam pipeline.opam
RUN opam install -y --deps-only .
COPY --chown=opam pipeline/. .
RUN sudo chown opam .

# Build the project.
RUN opam exec -- dune build --profile=release bin/main.exe

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

ARG TARGET_ARCH=amd64

RUN apt-get update \
    && apt-get install --no-install-recommends --assume-yes \
    netbase \
    ca-certificates \
    apt-transport-https \
    curl \
    ncat \
    postgresql-client \
    gnupg \
    lsb-release \
    git \
    libpq-dev \
    libsqlite3-dev \
    libev-dev \
    && curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg \
    && echo "deb [arch=${TARGET_ARCH} signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/debian $(lsb_release -cs) stable" \
    > /etc/apt/sources.list.d/docker.list \
    && apt-get update \
    && apt-get install docker-ce-cli graphviz --assume-yes \
    && rm -r /var/lib/apt/lists /var/cache/apt

WORKDIR /app
ENV PATH="/app/bin:${PATH}"

COPY ./pipeline/aslr_seccomp.json /app/aslr_seccomp.json
COPY ./pipeline/db/migrations /app/db/migrations
COPY --from=build /home/opam/.opam/4.14/bin/omigrate /app/bin/omigrate
COPY --from=build /home/opam/.opam/4.14/bin/ocluster-admin /app/bin/ocluster-admin
COPY --from=build /mnt/project/_build/default/bin/main.exe /app/bin/current-bench-pipeline
COPY ./pipeline/entrypoint.sh /app/entrypoint.sh
COPY ./environments/production.conf /app/production.conf

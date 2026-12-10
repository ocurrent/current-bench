FROM ocaml/opam:debian-13-ocaml-4.14@sha256:e18baac4bace4f2c6eeb1707b56dbc128c089f565cd6ccfb5d5c85fff4ce853b AS build
RUN sudo ln -f /usr/bin/opam-2.6 /usr/bin/opam && opam init --reinit -ni
RUN cd ~/opam-repository && git fetch -q origin master && git reset --hard 08d943b95c22c7b9adc3cb42edda01021aaa7faa && opam update
RUN opam install -y --depext-only ocluster.0.4.0
RUN opam install -y ocluster.0.4.0

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
RUN apt-get update && apt-get install libev4 libsqlite3-0 libgmp10 ca-certificates -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /var/lib/ocluster-scheduler
ENTRYPOINT ["/usr/local/bin/ocluster-scheduler"]
COPY --from=build \
  /home/opam/.opam/4.14/bin/ocluster-scheduler \
  /home/opam/.opam/4.14/bin/ocluster-admin \
  /usr/local/bin/

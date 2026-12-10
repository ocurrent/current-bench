(lang dune 3.7)

(name current-bench)

(generate_opam_files true)

(source
 (github ocurrent/current-bench))

(license "Apache-2.0")

(package
 (name current-bench)
 (synopsis "Run continuous benchmarks for repositories")
 (authors "Rizo I. <rizo@tarides.com>" "Gargi Sharma <gargi@tarides.com>")
 (maintainers
  "Ambre Austen Suhamy <ambre@tarides.com>"
  "Puneeth Chaganti <puneeth@tarides.com>"
  "Shakthi Kannan <shakthi@tarides.com>")
 (allow_empty)
 (depends
  (ocaml
   (>= 4.14))
  dune
  bechamel
  bos
  capnp-rpc-unix
  (cmdliner
   (>= 1.1.0))
  cohttp-lwt-unix
  (current
   (>= 0.7.5))
  current_ansi
  (current_docker
   (>= 0.7.5))
  (current_git
   (>= 0.7.5))
  (current_github
   (>= 0.7.5))
  (current_incr
   (>= 0.6))
  (current_ocluster
   (>= 0.4.0))
  (current_rpc
   (>= 0.7.5))
  (current_slack
   (>= 0.7.5))
  (current_web
   (>= 0.7.5))
  (dockerfile
   (>= 6.3.0))
  duration
  fpath
  logs
  (lwt
   (>= 5.7.0))
  (mtime
   (>= 2.0.0))
  (obuilder
   (>= 0.7.0))
  (obuilder-spec
   (>= 0.7.0))
  (ocluster-api
   (>= 0.4.0))
  (ocluster-worker
   (>= 0.4.0))
  omigrate
  postgresql
  (prometheus-app
   (>= 1.2))
  ptime
  rresult
  (timere
   (>= 0.9.0))
  timere-parse
  (yojson
   (>= 3.0.0))
  (alcotest :with-test)
  (alcotest-lwt
   (and
    (>= 1.0.0)
    :with-test))
  (conf-jq :with-test)))

(package
 (name cb-check)
 (synopsis "Json schema checker for current-bench")
 (authors "Ambre Austen Suhamy <ambre@tarides.com>")
 (maintainers "Ambre Austen Suhamy <ambre@tarides.com>")
 (depends
  (ocaml
   (>= 4.14))
  (yojson
   (>= 3.0.0))))

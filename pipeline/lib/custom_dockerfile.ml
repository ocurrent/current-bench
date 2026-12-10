open Current.Syntax
module Docker = Current_docker.Default

module Env = struct
  type t = {
    worker : string;
    image : string;
    dockerfile : [ `File of Fpath.t | `Contents of Dockerfile.t Current.t ];
    clock : string;
    config : Config.repo;
  }

  let compare a b =
    Stdlib.compare (a.worker, a.image, a.clock) (b.worker, b.image, b.clock)

  let pp f t = Fmt.pf f "%s %s" t.config.worker t.config.image

  let find config repository =
    Current.list_seq
    @@ List.map (fun conf ->
           let+ clock = Config.get_clock config conf in
           (clock, conf))
    @@ Config.find config repository
end

module Get_files = struct
  type t = unit

  let id = "get-files"

  module Key = struct
    type t = { commit : Current_git.Commit.t }

    let to_json t =
      `Assoc [ ("commit", `String (Current_git.Commit.hash t.commit)) ]

    let digest t = Yojson.Safe.to_string (to_json t)
    let pp f t = Yojson.Safe.pretty_print f (to_json t)
  end

  module Value = struct
    type t = string list

    (* convert string list to string *)
    let marshal t = String.concat "\n" t

    (* convert string to string list *)
    let unmarshal t = String.split_on_char '\n' t
  end

  open Lwt.Infix

  (* The path of current_git's local mirror holding [commit]. current_git
     0.6.4 doesn't expose it, but includes it in the marshalled commit.
     Replace with [Current_git.Commit.repo] once ocurrent >= 0.6.5. *)
  let local_repo commit =
    match Yojson.Safe.from_string (Current_git.Commit.marshal commit) with
    | `Assoc fields -> (
        match List.assoc_opt "repo" fields with
        | Some (`String repo) -> Ok repo
        | _ -> Error (`Msg "Commit has no local repository path"))
    | _ -> Error (`Msg "Unexpected format for marshalled commit")
    | exception Yojson.Json_error e -> Error (`Msg e)

  (* List the top-level entries of [commit] straight from the local mirror.
     [Current_git.with_checkout] would copy the mirror's whole .git (every
     fetched PR, several GB) into /tmp, and that copy is leaked whenever the
     pipeline dies while it exists. *)
  let build () job { Key.commit } =
    Current.Job.start job ~level:Current.Level.Harmless >>= fun () ->
    match local_repo commit with
    | Error _ as e -> Lwt.return e
    | Ok repo ->
        let cmd =
          [|
            "git";
            "-C";
            repo;
            "ls-tree";
            "-z";
            "--name-only";
            Current_git.Commit.hash commit;
          |]
        in
        Current.Process.check_output ~cancellable:true ~job ("", cmd)
        >|= Result.map (fun out ->
                String.split_on_char '\000' out
                |> List.filter (fun name -> name <> ""))

  let pp f key = Fmt.pf f "@[<v2>git file exists %a@]" Key.pp key
  let auto_cancel = true
end

module Cache = Current_cache.Make (Get_files)

let pp_commit = Fmt.(string)

let get_all_files ~repository =
  Current.component "get-files"
  |> let> commit = Repository.src repository in
     Cache.get () { Get_files.Key.commit }

let get_all_files ~cond ~repository =
  Current.component "run-benchmarks?"
  |> let** ok = cond in
     if ok then get_all_files ~repository else Current.return []

let install_opam_dependencies ~files =
  let opam_files = List.filter (String.ends_with ~suffix:".opam") files in
  let open Dockerfile in
  match opam_files with
  | [] -> empty
  | _ ->
      let targets =
        match
          List.filter (String.ends_with ~suffix:"-bench.opam") opam_files
        with
        | [] -> "."
        | bench_opam ->
            String.concat " "
              (List.map (fun filename -> "./" ^ filename) bench_opam)
      in
      copy ~chown:"opam:opam" ~src:[ "./*.opam" ] ~dst:"./" ()
      @@ run "opam exec -- opam pin -y -n --with-version=dev ."
      @@ run "opam exec -- opam install -y --depext-only %s" targets
      @@ run "opam exec -- opam install -y --deps-only --with-test %s" targets

let contains_at s1 s2 =
  let re = Str.regexp_string s2 in
  try
    let idx = Str.search_forward re s1 0 in
    Some idx
  with Not_found -> None

let extract_repo_id_dir_branch repo_url =
  let extract_repo_id_dir repo_url =
    let split_url = repo_url |> String.split_on_char '/' |> List.rev in
    let dir = split_url |> List.hd in
    let owner = List.nth split_url 1 in
    (owner ^ "/" ^ dir, dir)
  in
  match contains_at repo_url "/tree" with
  | None ->
      let repo_id, dir = extract_repo_id_dir repo_url in
      (* Assume main as default branch *)
      (repo_id, dir, "main")
  | Some idx ->
      let index = idx + 6 (* /tree/ *) in
      let branch = String.sub repo_url index (String.length repo_url - index) in
      let repo_url = String.sub repo_url 0 idx in
      let repo_id, dir = extract_repo_id_dir repo_url in
      (repo_id, dir, branch)

let dockerfile ~base ~files ~bench_repo =
  let open Dockerfile in
  from (Docker.Image.hash base)
  @@ run "sudo apt-get update"
  @@ run
       "sudo apt-get install -qq -yy --no-install-recommends libffi-dev \
        liblmdb-dev m4 pkg-config libgmp-dev libssl-dev libpcre3-dev"
  @@ run "sudo mv /usr/bin/opam-2.1 /usr/bin/opam"
  @@ run "opam remote add origin https://opam.ocaml.org"
  @@ run "opam update"
  @@ run "mkdir bench-dir && chown opam:opam bench-dir"
  @@ workdir "bench-dir"
  @@ copy ~chown:"opam:opam" ~src:[ "." ] ~dst:"." ()
  @@
  match bench_repo with
  | Some repo ->
      let repo_id, dir, branch = extract_repo_id_dir_branch repo in
      (* FIXME: We assume GitHub repositories. *)
      add
        ~src:
          [
            Fmt.str "https://api.github.com/repos/%s/git/refs/heads/%s" repo_id
              branch;
          ]
        ~dst:".bench-repo-gitinfo" ()
      @@ run "git clone --branch %s https://github.com/%s %s" branch repo_id dir
      @@ workdir "%s" dir
  | _ -> comment "No bench repo to clone" @@ install_opam_dependencies ~files

let dockerfile ~base ~files ~bench_repo =
  Dockerfile.crunch (dockerfile ~base ~files ~bench_repo)

let dockerfiles ~config ~repository =
  let default_file = "bench.Dockerfile" in
  let envs = Env.find config repository in
  let not_empty = Current.map (fun envs -> envs <> []) envs in
  let+ files = get_all_files ~cond:not_empty ~repository and+ envs = envs in
  let default_file_exists = List.mem default_file files in
  List.map
    (fun (clock, (conf : Config.repo)) ->
      let image, dockerfile =
        match conf.dockerfile with
        | Some custom_dockerfile ->
            (custom_dockerfile, `File (Fpath.v custom_dockerfile))
        | None when default_file_exists ->
            (default_file, `File (Fpath.v default_file))
        | None ->
            let image = conf.image in
            let docker =
              `Contents
                (let+ base = Config.find_image config image in
                 dockerfile ~base ~files ~bench_repo:conf.bench_repo)
            in
            (image, docker)
      in
      { Env.worker = conf.worker; image; dockerfile; clock; config = conf })
    envs

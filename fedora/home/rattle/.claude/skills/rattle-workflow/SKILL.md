---
name: rattle-workflow
description: Use before any work in Rattle or AnTT on this machine (.rt or .antt files, antt-project.json, a Bazel module that uses rattle), or when the user asks for a verified or proved program. Says where Rattle is, what is built, how to start a project outside its repository, and when Rattle is the wrong choice. The rattle and antt skills say how to write the code and proofs.
---

# Rattle on this machine

Rattle is a Rust-like language whose programs carry machine-checked proofs, and AnTT is the proof checker its
contracts are written in. These dotfiles keep Rattle's repository at a fixed commit, in
`~/.local/share/claude-skills/rattle`, called `RATTLE` below. Paths in the `rattle` and `antt` skills start there.

## Before anything

1. `command -v antt`: the proof checker. Missing? Ask the user to run `dot install`.
2. `command -v rattle`: the compiler. Missing? Rattle programs can't be built or proved yet. Tell the user to run
   `rattle-build`, which takes hours and 32 GB of memory. Never start it yourself without a yes. AnTT alone still
   checks `.antt` files meanwhile.
3. Read the `rattle` skill for `.rt` files, and the `antt` skill for specs and proofs. Neither language is Rust,
   Lean or Agda, whatever it looks like.

## Is it the right tool?

Rattle is a research preview: unmaintained, not security audited, with known holes
(`RATTLE/rattle/docs/THREAT_MODEL.md`), and only for x86-64 Linux. Use it where the user asks for it, or for an
experiment in proving code correct. Say so before using it for anything that others will depend on, and never use it
to check code from someone you don't trust.

## A project

Keep projects outside `RATTLE`, as the dotfiles replace what's in there.

**Rattle**, a folder that is a Bazel module:

- `.bazelversion`: a copy of `RATTLE/rattle/.bazelversion`
- `MODULE.bazel`, with the full path written out, as Bazel expands no `~`:

  ```
  bazel_dep(name = "rattle")
  local_path_override(module_name = "rattle", path = "/home/<user>/.local/share/claude-skills/rattle/rattle")
  ```

- `BUILD.bazel`:

  ```
  load("@rattle//bazel:rules.bzl", "rattle_binary")

  rattle_binary(name = "program", deps = ["@rattle//library/std"])
  ```

- `src/main.rt`, and `specs/` and `proofs/` as the `rattle` skill shows
- `.gitignore`: `/bazel-*` and `/MODULE.bazel.lock`

`bazel run //:program.dev` while working, and `bazel build //:program` for the verdict. The first build checks the
logic and the standard library, which takes minutes.

**AnTT alone**: `antt-project.json` beside `src/Lib.antt`, with full paths to the libraries:

```json
{"name": "demo", "mounts": {"std": "<RATTLE>/antt/lib", "native": "<RATTLE>/antt/lib/native"}, "native-extensions": ["nat"]}
```

`antt check src` gives the verdict.

## Saying it's done

A program is proved only when `bazel build` ends with 0 and nothing was waved through. Look for `proved = False`,
`unproved`, `axioms` and holes before you claim it, and tell the user about any that are there. Say in plain words
what the contract promises, since a proof is only as good as what it states. `rattle build --unproved` guarantees
nothing, not even memory safety.

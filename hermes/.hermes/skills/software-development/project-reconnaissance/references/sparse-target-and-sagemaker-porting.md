# Sparse-target and SageMaker porting reference

Use this when a target repository is nearly empty or the implementation exists only on another branch, and the requested destination is a SageMaker pipeline.

## Evidence-first branch recovery

1. Establish the target baseline without checking out or mutating branches:
   ```bash
   git status --short --branch
   git log --oneline --decorate --all --max-count=20
   git ls-tree -r --name-only HEAD
   git branch -a
   ```
2. Enumerate candidate branch contents directly:
   ```bash
   git ls-tree -r --name-only origin/<candidate>
   git diff --stat HEAD..origin/<candidate>
   git show origin/<candidate>:README.md
   git show origin/<candidate>:path/to/high-signal-file.py
   ```
3. Treat the candidate branch as source material, not as a finished implementation. Compare its entrypoint, package imports, tests, Dockerfile, CI, and pipeline wiring against a known-good repository before planning to port it.
4. Record the distinction explicitly: current checked-out tree, candidate source branch, and reference implementation. Do not claim the target already contains files that exist only on the remote branch.

## SageMaker pipeline comparison checklist

For each reference pipeline, inspect the actual builder interface before copying patterns:

- `PipelineSession` versus plain `Session`;
- `ProcessorBuilder` arguments, including image, role, environment, network config, and tags;
- `ProcessingInput`/`ProcessingOutput` destinations and the paths consumed by scripts;
- task script filenames and the command SageMaker invokes;
- step ordering and property/data dependencies;
- pipeline definition versus explicit upsert/start/schedule actions;
- environment-specific image, bucket, role, and network configuration.

Check path contracts mechanically. A script's default input path, a `ProcessingInput.destination`, a Docker `WORKDIR`, and a downstream step's input root must agree. A filename mismatch or a directory mismatch is a migration defect even if every module imports successfully.

## Planning implications

When the target is sparse, the plan should include a baseline-import/bootstrap task before feature work, identify the exact source branch and files to port, and add tests around the first executable vertical slice. Separate offline definition-generation tests from live AWS smoke execution. Treat import-time cloud calls, implicit singleton configuration, hard-coded paths, and silent partial outputs as risks to eliminate before deployment.

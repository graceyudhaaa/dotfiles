# Private Registry Base-Image Validation

Use when a CI or Docker base image moves from a public registry to a private organizational registry.

## Workflow

1. Check that credential environment variables are set without printing values. Do not enable shell tracing around secrets.
2. Authenticate using the user's exact approved command. Pipe the password through stdin; never place it in command arguments or logs. A successful `docker login` proves authentication only.
3. Pull every candidate reference explicitly. Record the returned image digest and platform so tag availability is separate from build verification.
4. Inspect the actual image: Python and required build tools (`uv`, for uv-based jobs), default user, and native shared libraries required by test imports. Use `docker run`/`ldconfig` or a small `ctypes.util.find_library` probe. Do not assume a minimal image includes GLib, OpenGL, Qt, or font libraries based on its name.
5. Keep apt installation in the CI job when the selected base lacks required native packages. Only remove those installs after an image-level probe or test proves the image includes them.
6. Reproduce the CI job in the candidate image: install the same system packages, run the lock/sync steps, exact pytest selection, and scoped lint/type checks. Use a fresh temporary uv environment to avoid reusing a host `.venv` mounted into the container.
7. Build every affected Dockerfile stage with `--pull`. If root and secondary Dockerfiles both exist, inspect and build both when both are maintained.
8. Report registry login, image pulls, Docker builds, local/container CI-equivalent tests, and actual GitLab pipeline status as separate evidence. A local container pass does not prove a remote GitLab pipeline passed.

Example shape (substitute the registry and tags the user approved):

```sh
echo "$UV_INDEX_GITLAB_PASSWORD" | docker login "registry.gitlab.com/<group>/<image-project>" -u "$UV_INDEX_GITLAB_USERNAME" --password-stdin
docker pull registry.gitlab.com/<group>/<image-project>/python:<tag>
docker run --rm registry.gitlab.com/<group>/<image-project>/python:<tag> sh -c 'python --version; uv --version'
```

Do not change the registry path, tag, or credential variable names supplied by the user without checking first. Redact all credential values from output.
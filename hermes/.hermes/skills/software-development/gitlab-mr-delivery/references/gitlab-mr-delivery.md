# GitLab MR delivery reference

## SSH push-option creation

GitLab can create an MR during a ref update:

```bash
git push origin HEAD:<feature-branch> \
  -o merge_request.create \
  -o merge_request.target=<target-branch> \
  -o merge_request.title='concise title' \
  -o merge_request.description='single-line verification summary'
```

Push-option descriptions must not contain newline characters. A no-op push may return `Everything up-to-date` without proving an MR was created; require a returned MR URL or read-back through an authenticated API/CLI.

## Web fallback

A prefilled form URL can be constructed from the GitLab project URL:

```text
<project>/-/merge_requests/new?merge_request%5Bsource_branch%5D=<url-encoded-source>&merge_request%5Btarget_branch%5D=<url-encoded-target>
```

This opens an MR form; it is not an MR URL and must be labeled as a manual creation fallback.

## Final evidence checklist

- commit hash and subject
- remote branch and `git ls-remote` confirmation
- target branch
- actual MR URL and IID, if created
- test/lint/type results
- whether local plans remain ignored or untracked

# Django DatabaseWrapper Thread-Affinity Failures

Use this procedure when a Django traceback ends with an error like:

`DatabaseWrapper objects created in a thread can only be used in that same thread`

## What the traceback proves

The wrapper for the named database alias was created with a native thread identity different from the identity of the thread attempting to use it. This proves cross-thread wrapper use at that call site. It does not, by itself, identify the code that transferred, retained, or exposed the wrapper, nor prove that the database server or a tracing library caused the problem.

Separate two questions:

1. Why did this database wrapper cross a native-thread boundary?
2. Did an exception handler, retry, or fallback perform another write and mask the original exception?

A secondary database write can be a confirmed independent bug without explaining the initial thread-affinity violation. Test and report those outcomes separately.

## Investigation sequence

1. Read the full traceback. Record the database alias, wrapper creation thread ID, current thread ID, first failing ORM operation, and whether the exception is retried while handling itself.
2. Trace the exact ORM call to its model manager, router, request middleware, and any executor/async/task boundary. Search the request path for `ThreadPoolExecutor`, `threading.Thread`, `run_in_executor`, `to_thread`, `sync_to_async`, and cached connections/cursors.
3. Inspect the actual deployed image and serving configuration, not only source defaults. Check the WSGI/ASGI entry point, worker model, native thread settings, greenlet/gevent monkey patching, app loading, tracing bootstrap, and versions. Treat each as a hypothesis until it correlates with a reproduction.
4. In a controlled staging reproduction, record only non-sensitive execution metadata at request entry, first ORM access, and the failing ORM write: process ID, `threading.get_ident()`, greenlet/task identity when relevant, routed alias, wrapper object identity, and wrapper `_thread_ident`. Do not log request payloads, headers, credentials, SQL, or personal data for this diagnostic.
5. Compare those observations to locate the first boundary where wrapper identity is reused under a different native thread. If the deployed image/config differs from the inspected checkout, investigate the artifact/configuration mismatch before changing application logic.
6. Reproduce the same exception signature in a focused automated test or controlled integration harness before selecting a primary fix. A test that merely demonstrates Django rejects cross-thread wrapper use does not prove the service's actual path is fixed.

## Safe remediation principles

- Keep a Django database wrapper, cursor, and connection-bound ORM state on the native thread that owns it.
- If application code offloads work, pass plain values and execute the entire ORM operation in the worker's own Django connection context. Use `close_old_connections()` only for connection lifecycle at a genuine worker boundary; it does not make a shared wrapper safe.
- For an async adapter, run ORM work in Django's thread-sensitive synchronous context. Do not mark database operations `thread_sensitive=False` as a workaround.
- If the actual worker configuration causes the crossing, change only the proven setting and validate throughput, connection counts, signals, and observability in staging before rollout.
- Never use `allow_thread_sharing=True`, mutate Django's private connection locals, catch-and-ignore the database error, or blindly disable gevent/native threads/tracing based only on stack-frame presence.

## Error-handler regression

If the handler retries the same database insert after catching `DatabaseError`, add a separate regression proving it no longer performs that write. Report this as a masking/secondary failure fix, not as proof that the original connection ownership problem is solved.

For each independent code change, use RED-GREEN:

1. Add the narrowest test that exercises the actual view or execution boundary.
2. Run that named test and confirm it fails for the expected database behavior, not setup/import problems.
3. Make the minimal change.
4. Re-run the named test, then the relevant module and Django system checks.
5. Verify the same request under the deployed worker model in staging; confirm both response and absence of the original traceback.

## Reporting standard

State separately:

- Confirmed: exact alias and thread identities from the traceback; exact code path; any retry behavior established from source.
- Hypothesis: worker, async, gevent, or instrumentation involvement not yet reproduced.
- Not established: runtime causality, deployment status, and resolution unless verified.
- Validation: exact test command/output and staging request result.

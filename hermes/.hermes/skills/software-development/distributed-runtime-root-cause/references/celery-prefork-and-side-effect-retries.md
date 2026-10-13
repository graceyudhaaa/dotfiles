# Celery prefork lifecycle and notification retries

Use this reference when a Celery task combines process-local runtime setup with an irreversible operation and a downstream completion notification.

## Failure pattern

A broad task-level `try/except` often includes rendering/upload plus a success notification. If the upload succeeds but the notification raises on a non-2xx response or transport error, the handler may label the whole job failed, emit an error event, and DLQ/retry the original input. A redrive can repeat a completed upload.

## Safer boundaries

1. Identify irreversible stages and their success point (for example, after the remote upload returns success).
2. Keep notification delivery outside the primary operation's failure classification. A separate Celery notification task is one option; a durable outbox is stronger when notification delivery must never be lost.
3. Configure bounded autoretry for transient notification errors such as `requests.exceptions.RequestException`. Do not retry the primary task just to retry its result event.
4. Explicitly route the notification task to a queue the deployed worker consumes. Verify task registration by its canonical task name and the route configuration; Celery's decorated task can be a `PromiseProxy` whose identity differs from the concrete task in `app.tasks`.
5. Treat inability to publish the notification task as a separate condition. Celery's broker-publish retry and the notification task's HTTP retry are different layers. If publish retries are exhausted and there is no durable outbox, log/alert and avoid re-running completed primary work; acknowledge that delivery can be lost.

## Prefork initialization

Celery task objects are registered in the parent before prefork workers execute. Do not create `QApplication` or initialize other fork-sensitive state in `Task.__init__` or as an import side effect. Connect initialization to `celery.signals.worker_process_init`, retain any required application object for the life of that child, and let a failed initialization fail worker startup rather than silently serving requests without required resources.

Verify the boundary in two ways:

- A fresh subprocess imports the worker module and confirms parent-process runtime state (for Qt, `QApplication.instance()`) is still empty.
- A unit test patches the initializer and emits `worker_process_init`, confirming the registered hook invokes it.

## Regression test pattern

- Exercise the worker through successful primary work and assert the upload/commit call count is exactly one.
- Cause the separate notification operation to raise a representative transient transport exception and verify Celery requests a notification retry while the primary call count remains one.
- Simulate notification-task publish failure and verify it is logged/contained rather than converted into a primary-work failure or original-input DLQ redrive.
- Assert the notification task's route points to the worker's consumed queue.

Celery autoretry wrappers use `Task.retry()`. Calling a task's `.run()` directly can mark it as called directly, causing the original exception to propagate instead of the usual `Retry` sentinel. For a focused unit test without worker sleeps or broker access, patch the task's `retry` method with a sentinel exception and assert the autoretry wrapper calls it; alternatively exercise a worker/eager harness configured for retries. Do not mistake the direct-call behavior for a missing retry configuration.

Keep the external producer-to-Celery envelope contract separate from this local worker test: a synthetic full-envelope fixture verifies the chosen adapter path, not the live producer boundary.

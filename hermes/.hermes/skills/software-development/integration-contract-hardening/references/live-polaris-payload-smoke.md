# Live Polaris Payload-Size Smoke Test

Use this only when a user explicitly authorizes a live publish and the destination is confirmed to be a non-production test topic. A dry run is not permission to publish.

## Procedure

1. Resolve the endpoint, topic, and publisher ID from the selected environment's configuration. Before constructing a client, assert the host is the intended non-production endpoint and the topic is the intended test topic; do not silently fall back to production defaults.
2. Select exactly one event whose combined `add_user_ids` and `remove_user_ids` count reaches the configured operation cap. If payload length is the concern, among cap-sized events choose the one with the largest serialized HTTP request body, not merely the first event at the cap.
3. Measure the body using the serializer used by the installed publisher. For a publisher that passes `json=payload` to Python Requests, measure the prepared request body; compact `json.dumps(..., separators=(",", ":"))` undercounts because Requests uses its default JSON separators.

   ```python
   prepared = requests.Request("POST", url, json=payload).prepare()
   body = prepared.body
   body_bytes = len(body if isinstance(body, bytes) else body.encode("utf-8"))
   ```

   Inspect the publisher implementation first. If it serializes differently, use its actual serialization path or a prepared request from the same client rather than assuming Requests behavior.
4. Preserve the selected contract payload and its required metadata. Validate the combined operation count and serialized body size immediately before sending. Send only that one payload; never invoke the full dry-run batch for a size smoke test.
5. Disable application-level retries for a one-off live smoke test when possible. If the connection fails or times out after sending, treat acceptance as ambiguous and do not blindly repeat the publish; reconcile using the message ID/idempotency key or an approved readback path.
6. Record only target environment/topic, operation counts, request-body byte count, and the provider acknowledgement (status/message ID). Do not print credentials. State clearly that a successful publish acknowledgement proves endpoint acceptance, not downstream consumer processing; verify consumer delivery separately if that is part of the test.

## Report

Summarize the environment/topic, selected request, combined operation count, exact encoded JSON body size, and provider acknowledgement. Explicitly distinguish Polaris acceptance from downstream processing. Never imply production was tested when the publish went to staging or a test topic.
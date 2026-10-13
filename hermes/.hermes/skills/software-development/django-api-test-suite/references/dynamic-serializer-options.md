# Dynamic serializer views and OPTIONS regression coverage

## Pattern
Django REST Framework `CreateAPIView` metadata generation calls `view.get_serializer()` for `OPTIONS`. A view that validates request data dynamically inside an executor can still need a class-level `serializer_class` for metadata generation. If omitted, authenticated `OPTIONS` requests can raise an assertion and return HTTP 500.

Minimal compatibility declaration:

```python
from rest_framework import serializers

class PredictionView(BaseView):
    serializer_class = serializers.Serializer
```

Keep request validation in the executor when serializer selection depends on route, site, model, or API version. Add a regression test that calls `self.client.options(reverse(...))` and asserts HTTP 200; patch permissions only when the test is intended to isolate metadata generation.

## Verification
Run the focused OPTIONS test together with the affected POST tests. A full Django suite can be resource-intensive; distinguish assertion failures from an external process kill and report them separately.

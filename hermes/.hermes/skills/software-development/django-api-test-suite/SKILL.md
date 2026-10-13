---
name: django-api-test-suite
description: "Build comprehensive REST API test suites with fixtures."
---

# Django API Test Suite Pattern

## Overview
Build production-ready Django REST Framework test suites with full mock coverage, zero external dependencies, and scalable architecture using base class fixtures and decorator patterns.

**When**: Testing multiple API endpoints with different versions, models, categories, or parameter combinations. Especially when production has limited versions (v1, v2, v3) or model names (4+ variants).

**Key Outcome**: 30–40 comprehensive tests covering all combinations, all external dependencies mocked, all tests passing in 5–10 seconds, CI/CD ready.

---

## Core Pattern

### Dynamic serializers and OPTIONS metadata
When a `CreateAPIView` validates payloads dynamically in an executor, still declare a serializer class on the view so DRF can generate `OPTIONS` metadata. Otherwise an OPTIONS request can raise `AssertionError: ... should either include a serializer_class ...` and return HTTP 500. Add an explicit OPTIONS regression test alongside the POST route tests. See `references/dynamic-serializer-options.md`.

For a metadata-only compatibility fix, `serializers.Serializer` is sufficient; do not replace the executor's runtime validation unless the API contract requires it.

### 1. Base Test Case with Fixtures
```python
class BasePricingTestCase(APITestCase):
    def setUp(self):
        self.client = APIClient()
        self.site_code = "your_site"
        
        # Common headers
        self.headers = {
            "X-Custom-Header": self.site_code,
            "Content-Type": "application/json",
        }
        
        # Pre-defined payloads for each model/variant
        self.payloads = {
            "model-a": { "field1": "val", "field2": 42, ... },
            "model-b": { "field1": "val", "field3": "inspection", ... },
        }
        
        # Expected response structure
        self.expected_response = {
            "result": 12345,
            "status": "success",
            "metadata": {...}
        }
    
    def _create_mock_executor(self, response_data):
        """Factory for consistent mock objects."""
        mock = Mock()
        mock.execute.return_value = response_data
        return mock
```

**Benefit**: All tests inherit common setup. No repetition. Payloads defined once, reused 30 times.

### 2. Cartesian Test Coverage
For N versions × M models, create N×M tests, not one parametrized test:
```python
class EndpointWithoutCategoryTests(BasePricingTestCase):
    # v1 × listing-price
    def test_v1_listing_price_prediction(self, ...):
        ...
    
    # v1 × tcp-with-insp
    def test_v1_tcp_with_insp_prediction(self, ...):
        ...
    
    # v2 × listing-price
    def test_v2_listing_price_prediction(self, ...):
        ...
```

**Why not parametrize?** Each test is explicit, independent, and easy to isolate in CI/CD or local runs. 30 test names in the output are worth more than one `(v1, listing-price)` output line for debugging.

### 3. Decorator Stack & Mock Injection
```python
@patch('app.views.ExecutorV3')       # 5th arg (outermost)
@patch('app.views.ExecutorV1')       # 4th arg
@patch('app.utils.permission_check') # 3rd arg
@patch('app.utils.get_category')     # 2nd arg
@patch('app.utils.get_site_code')    # 1st arg (innermost)
def test_v1_model_a(self, 
                    mock_site, mock_category, mock_perm,
                    mock_exec_v1, mock_exec_v3):
    # Decorators applied BOTTOM-TO-TOP → args in REVERSE ORDER
    mock_site.return_value = self.site_code
    mock_category.return_value = "category_value"
    mock_perm.return_value = None  # Bypass auth
    
    mock_executor = self._create_mock_executor([self.expected_response])
    mock_exec_v1.return_value = mock_executor
    
    # Now test
    response = self.client.post(
        reverse('endpoint-name', 
                kwargs={'version': 'v1', 'model': 'model-a'}),
        data=json.dumps(self.payloads['model-a']),
        headers=self.headers,
        content_type='application/json'
    )
    
    self.assertEqual(response.status_code, status.HTTP_200_OK)
    self.assertEqual(response.data[0]['result'], self.expected_response['result'])
```

**Key points**:
- Decorator order matters: bottom decorator → first argument.
- Mock early (site code, permissions) to avoid nested auth/header issues.
- Executor mock returns list (or dict) matching real API response.
- Use `reverse()` with kwargs to test routing; name patterns like `'endpoint-name'` must match `urls.py`.

### 4. Edge Cases & Error Scenarios
```python
class EdgeCaseTests(BasePricingTestCase):
    @patch('app.views.Executor')
    @patch('app.utils.get_site_code')
    def test_missing_required_header(self, mock_site, mock_exec):
        """Header absent → permissions may fail or default."""
        mock_site.return_value = None
        
        response = self.client.post(
            reverse(...),
            data=json.dumps(self.payloads['model-a']),
            headers={},  # No X-Custom-Header
            content_type='application/json'
        )
        
        # Assert 400, 403, or custom behavior
        self.assertIn(response.status_code, [400, 403])
    
    @patch('app.views.Executor')
    @patch('app.utils.get_site_code')
    def test_invalid_json(self, mock_site, mock_exec):
        """Malformed JSON → Django returns 400."""
        response = self.client.post(
            reverse(...),
            data="invalid json{",
            headers=self.headers,
            content_type='application/json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
    
    @patch('app.views.Executor')
    @patch('app.utils.get_site_code')
    def test_executor_exception(self, mock_site, mock_exec):
        """Executor raises → error is propagated or caught."""
        mock_exec.return_value.execute.side_effect = Exception("Model load failed")
        
        response = self.client.post(...)
        # Assert 500 or custom error response
```

### 5. Response Validation
```python
class ResponseFormatTests(BasePricingTestCase):
    @patch('app.views.Executor')
    def test_response_has_required_fields(self, mock_exec):
        mock_exec.return_value.execute.return_value = [self.expected_response]
        
        response = self.client.post(...)
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIsInstance(response.data, list)
        
        required = ['result', 'status', 'metadata']
        for field in required:
            self.assertIn(field, response.data[0])
    
    @patch('app.views.Executor')
    def test_response_field_types(self, mock_exec):
        mock_exec.return_value.execute.return_value = [self.expected_response]
        
        response = self.client.post(...)
        data = response.data[0]
        
        self.assertIsInstance(data['result'], int)
        self.assertIsInstance(data['status'], str)
        self.assertIsInstance(data['metadata'], dict)
```

---

## Structure: 5 Test Classes, ~30–40 Tests

| Class | Tests | Purpose |
|-------|-------|---------|
| `BasePricingTestCase` | — | Fixtures, payloads, mock factory |
| `Endpoint1Tests` | N × M | All version/model combos without category |
| `Endpoint2Tests` | N × M | All version/model combos with category |
| `EdgeCaseTests` | 4–6 | Missing headers, invalid JSON, exceptions |
| `ResponseFormatTests` | 2–3 | Required fields, data types, structure |

**Total**: N versions × M models × 2 endpoints + 6–9 edge/validation = typically 30–40 tests.

---

## Mocking Strategy

### What to Mock
1. **Executors** — Cores of the business logic; mock to return known responses.
   ```python
   @patch('app.views.CarPriceExecutor')
   @patch('app.views.CarPriceExecutorV3')
   ```

2. **Utilities** — Extract headers, category, auth, site code.
   ```python
   @patch('app.utils.get_site_code')
   @patch('app.utils.get_or_set_category')
   @patch('app.utils.permission_class')
   ```

3. **External APIs** — Any `requests.get()`, Redis, database calls outside ORM.
   ```python
   @patch('app.external_api.fetch_data')
   ```

### What NOT to Mock
- Django ORM (use test database, in-memory SQLite).
- REST Framework serializers (let them validate; mocking defeats the test).
- View methods themselves (test the real view; mock its dependencies).

### Mock Configuration Checklist
- [ ] Mock returns same type and structure as real API.
- [ ] Mock list endpoints return list (even if length 1), not single dict.
- [ ] Mock status codes match production (200 for success, 400 for validation, etc.).
- [ ] No `side_effect = Exception` unless testing error paths.
- [ ] Verify mock was called: `mock_executor.assert_called()`.

---

### Test bootstrap without a project database

For a view-level test that replaces ORM writes with mocks and does not exercise database-backend semantics, a temporary settings module may bootstrap Django's runner when local database configuration is absent. Keep this test-only: override every database alias to in-memory SQLite in a module outside the checkout, use dummy required environment values, and do not edit project settings. Run only the focused test with the alternate settings and label the result noncanonical; SQLite does not validate production backend semantics or migrations. For those contracts, use the intended test database.

For pure middleware, resolver, and settings contracts that do not need ORM behavior, prefer database-free pytest tests with `RequestFactory` and the pytest-django `settings` fixture instead of `TestCase`/`APITestCase`, which can request database setup. Test import-time defaults such as `SITE_CODE` in a subprocess with that variable removed from the environment; assert both the resolved setting and derived configuration, while separately checking an explicit override. Keep expected route exemptions as literal test data and assert equality with the implementation's set, so deleting an exemption cannot silently shrink the parametrized coverage. See `references/db-free-django-contract-tests.md` for the pattern and verification recipe.

## Running Tests

### Full Suite
```bash
source .venv/bin/activate
python manage.py test app.tests -v 2
```

### Specific Test Class
```bash
python manage.py test app.tests.Endpoint1Tests -v 2
```

### Single Test
```bash
python manage.py test app.tests.Endpoint1Tests.test_v1_model_a -v 2
```

### With Keepdb (reuse test DB)
```bash
python manage.py test app.tests --keepdb -v 2
```

---

## Pitfalls

### 1. Decorator Order Confusion
**Problem**: Arguments don't match decorators.
```python
@patch('app.views.Executor')      # Will be mock_exec (last arg)
@patch('app.utils.get_site')      # Will be mock_site (first arg) ❌
def test(self, mock_site, mock_exec):
    pass
```
**Fix**: Decorators are BOTTOM-TO-TOP. Reverse the argument order:
```python
def test(self, mock_exec, mock_site):
    pass
```

### 2. Mock Return Type Mismatch
**Problem**: Executor mock returns dict, but real executor returns list.
```python
mock_executor.execute.return_value = {"price": 100}  # ❌
```
**Fix**: Return list of dicts:
```python
mock_executor.execute.return_value = [{"price": 100}]  # ✅
```

### 3. Single Parametrized Test vs. Cartesian Tests
**Problem**: One test with 30 parameter combos is hard to isolate.
```python
@parameterized.expand([(v, m) for v in versions for m in models])
def test_all_combos(self, version, model):  # ❌
```
**Fix**: Write 30 explicit tests. Each gets a name; each can be run standalone:
```bash
python manage.py test app.tests.Endpoint1Tests.test_v1_model_a -v 2
```

---

## CI/CD Integration

### GitHub Actions
```yaml
- name: Test API Endpoints
  run: |
    cd app
    python manage.py test app.tests --keepdb -v 2
```

### GitLab CI
```yaml
test_api:
  script:
    - cd app && python manage.py test app.tests -v 2
```

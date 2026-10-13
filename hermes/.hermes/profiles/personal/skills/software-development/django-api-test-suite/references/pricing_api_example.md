# Real-World Example: Pricing API (3 versions, 4 models, 2 endpoints)

## Problem
Test a production pricing API that:
- Serves 3 versions (v1, v2, v3) with different executors
- Supports 4 prediction models (listing-price, tcp-with-insp, tcp-without-insp, tcp-self-insp)
- Has 2 endpoint patterns:
  - `POST /pricing/api/{version}/{model_name}/predict/`
  - `POST /pricing/api/{version}/car/{model_name}/predict/`

## Solution: 5 Test Classes, 30 Tests

### Test Classes

1. **BasePricingTestCase**
   - setUp() initializes APIClient, headers, payloads
   - _create_mock_executor() factory for consistent mocks
   - Pre-defined payloads for all 4 models

2. **CarPricePredictionWithoutCategoryTests** (12 tests)
   - test_v1_listing_price_prediction
   - test_v1_tcp_with_insp_prediction
   - test_v1_tcp_without_insp_prediction
   - test_v1_tcp_self_insp_prediction
   - test_v2_* (4 tests)
   - test_v3_* (4 tests)

3. **CarPricePredictionWithCategoryTests** (12 tests)
   - test_v1_car_listing_price_prediction
   - test_v1_car_tcp_with_insp_prediction
   - test_v1_car_tcp_without_insp_prediction
   - test_v1_car_tcp_self_insp_prediction
   - test_v2_car_* (4 tests)
   - test_v3_car_* (4 tests)

4. **CarPricePredictionEdgeCasesTests** (4 tests)
   - test_missing_site_code_header
   - test_invalid_json_payload
   - test_empty_payload
   - test_executor_raises_exception

5. **CarPricePredictionResponseFormatTests** (2 tests)
   - test_response_contains_required_fields
   - test_response_data_types

### Mocks (5 Total)
- `@patch('price.views.CarPriceExecutor')` — v1/v2 logic
- `@patch('price.views.CarPriceExecutorV3')` — v3 logic
- `@patch('price.views.get_site_code')` — Extract X-Panamera-Sitecode header
- `@patch('price.views.get_or_set_category')` — Extract/set category from URL
- `@patch('price.views.permission_class')` — Bypass auth checks

### Payloads (4 Models)
```python
self.payloads = {
    "listing-price": {
        "make": "Hyundai", "model": "Creta", "variant": "SX",
        "mileage": 50000, "year": 2020, "first_owner": 1,
        "registration_place": 1500404219
    },
    "tcp-with-insp": {
        "make": "Hyundai", "model": "Creta", "variant": "SX",
        "mileage": 50000, "year": 2020, "first_owner": 1,
        "registration_place": 1500404219, "inspection_result": "good"
    },
    "tcp-without-insp": { ... },
    "tcp-self-insp": { ... }
}
```

### Expected Response (All Models)
```python
self.expected_response = {
    "predicted_price": 800000,
    "min_price": 750000,
    "max_price": 850000,
    "currency": "INR",
    "condition": "good"
}
```

## Key Patterns

### 1. Decorator Order (Critical)
```python
@patch('price.views.CarPriceExecutor')         # LAST arg
@patch('price.views.CarPriceExecutorV3')       # 4th arg
@patch('price.views.permission_class')         # 3rd arg
@patch('price.views.get_or_set_category')      # 2nd arg
@patch('price.views.get_site_code')            # FIRST arg
def test_v1_listing_price_prediction(self, 
                                     mock_site_code,
                                     mock_category,
                                     mock_permission,
                                     mock_executor_v1,
                                     mock_executor_v3):
```

**Decorators BOTTOM-TO-TOP → Args in REVERSE ORDER**

### 2. Mock Configuration
```python
mock_site_code.return_value = "olxin"
mock_category.return_value = "car"
mock_permission.return_value = None  # Bypass auth

mock_executor = self._create_mock_executor([self.expected_response])
mock_executor_v1.return_value = mock_executor
```

### 3. Single Test Method
```python
url = reverse('price-api:car-price-prediction', 
             kwargs={'version': 'v1', 'model_name': 'listing-price'})

response = self.client.post(
    url,
    data=json.dumps(self.payloads['listing-price']),
    headers=self.headers,
    content_type='application/json'
)

self.assertEqual(response.status_code, status.HTTP_200_OK)
self.assertEqual(response.data[0]['predicted_price'], 
                 self.expected_response['predicted_price'])
```

## Running

### Full Suite
```bash
python manage.py test price.tests -v 2
```
Expected: 30 tests pass in ~5-10 seconds

### Specific Endpoint
```bash
python manage.py test price.tests.CarPricePredictionWithoutCategoryTests -v 2
```

### Single Test
```bash
python manage.py test price.tests.CarPricePredictionWithoutCategoryTests.test_v1_listing_price_prediction -v 2
```

### Ad Hoc Sampling
```bash
python manage.py test \
  price.tests.CarPricePredictionWithoutCategoryTests.test_v1_listing_price_prediction \
  price.tests.CarPricePredictionWithCategoryTests.test_v3_car_tcp_with_insp_prediction \
  price.tests.CarPricePredictionEdgeCasesTests.test_invalid_json_payload \
  -v 2
```

## Verification

### Static
```bash
python -m py_compile price/tests.py              # Syntax
python validate_tests.py                         # Structure
```

### Ad Hoc
Run 1-2 tests from each class to spot-check coverage.

### Full
Run all 30 tests to verify full suite.

## Files Created (Session Example)
- `price/tests.py` (42 KB, 1167 lines)
- `TEST_DOCUMENTATION.md` (13 KB)
- `run_tests.sh` (Test runner)
- `validate_tests.py` (Validator)
- `references/` (Mock patterns, payloads, error scenarios)

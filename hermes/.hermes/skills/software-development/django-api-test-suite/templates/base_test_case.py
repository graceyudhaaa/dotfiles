"""
Base Test Case Template for Django API Test Suites

Copy and customize this to your API's needs. Adjust:
- Site code header name (e.g., X-Panamera-Sitecode)
- Payload fields for each model variant
- Expected response structure
- Mock paths (app.views.*, app.utils.*)
"""

import json
from unittest.mock import Mock, patch
from django.urls import reverse
from rest_framework.test import APITestCase, APIClient
from rest_framework import status


class BaseApiTestCase(APITestCase):
    """Base class for all API endpoint tests.
    
    Provides common setup, test data, and helper methods.
    Inherit from this; do NOT test it directly.
    """

    def setUp(self):
        """Initialize test client, headers, payloads, and expected responses."""
        self.client = APIClient()
        self.site_code = "your_site_code"
        
        # Common request headers
        self.headers = {
            "X-Custom-Header": self.site_code,
            "Content-Type": "application/json",
        }
        
        # Pre-defined payloads for each model/variant
        # Copy these; adjust field names to match your serializer
        self.payloads = {
            "model-a": {
                "field1": "value1",
                "field2": 42,
                "field3": "category_a",
            },
            "model-b": {
                "field1": "value1",
                "field2": 42,
                "field4": "inspection_result",
            },
            # Add more as needed
        }
        
        # Expected response structure (mock will return this)
        self.expected_response = {
            "result": 12345,
            "status": "success",
            "metadata": {"key": "value"},
        }

    def _create_mock_executor(self, response_data):
        """Factory for consistent mock executor objects.
        
        Args:
            response_data: Typically a list of dicts matching expected_response.
        
        Returns:
            Mock object with execute() method returning response_data.
        """
        mock = Mock()
        mock.execute.return_value = response_data
        return mock


class EndpointWithoutCategoryTests(BaseApiTestCase):
    """Test endpoint without category parameter.
    
    Example: POST /api/v1/model-a/predict/
    
    For each version and model combination, create one test.
    N versions × M models = N×M tests (not parametrized).
    """

    @patch('app.views.ExecutorV1')
    @patch('app.views.ExecutorV3')
    @patch('app.utils.permission_check')
    @patch('app.utils.get_category')
    @patch('app.utils.get_site_code')
    def test_v1_model_a(self, 
                        mock_site, mock_cat, mock_perm,
                        mock_exec_v3, mock_exec_v1):
        """Test v1 + model-a combination.
        
        Decorators applied BOTTOM-TO-TOP:
        - @patch(...get_site_code) → mock_site (first arg)
        - @patch(...get_category) → mock_cat (second arg)
        - @patch(...permission_check) → mock_perm (third arg)
        - @patch(...ExecutorV3) → mock_exec_v3 (fourth arg)
        - @patch(...ExecutorV1) → mock_exec_v1 (fifth arg / last)
        """
        # Configure mocks
        mock_site.return_value = self.site_code
        mock_cat.return_value = None  # No category for this endpoint
        mock_perm.return_value = None  # Bypass permissions
        
        mock_executor = self._create_mock_executor([self.expected_response])
        mock_exec_v1.return_value = mock_executor
        
        # Make request
        url = reverse('endpoint-name', 
                     kwargs={'version': 'v1', 'model': 'model-a'})
        response = self.client.post(
            url,
            data=json.dumps(self.payloads['model-a']),
            headers=self.headers,
            content_type='application/json'
        )
        
        # Assert
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIsInstance(response.data, list)
        self.assertEqual(response.data[0]['result'], 
                        self.expected_response['result'])

    # Copy the above pattern for each version × model combo
    # test_v2_model_a, test_v2_model_b, ..., test_v3_*, etc.


class EndpointWithCategoryTests(BaseApiTestCase):
    """Test endpoint with category parameter.
    
    Example: POST /api/v1/car/model-a/predict/
    
    Same pattern as EndpointWithoutCategoryTests but with category in URL.
    """

    @patch('app.views.ExecutorV1')
    @patch('app.views.ExecutorV3')
    @patch('app.utils.permission_check')
    @patch('app.utils.get_category')
    @patch('app.utils.get_site_code')
    def test_v1_car_model_a(self, 
                            mock_site, mock_cat, mock_perm,
                            mock_exec_v3, mock_exec_v1):
        """Test v1 + car + model-a combination."""
        mock_site.return_value = self.site_code
        mock_cat.return_value = "car"  # Set category
        mock_perm.return_value = None
        
        mock_executor = self._create_mock_executor([self.expected_response])
        mock_exec_v1.return_value = mock_executor
        
        url = reverse('endpoint-name', 
                     kwargs={'version': 'v1', 'category': 'car', 'model': 'model-a'})
        response = self.client.post(
            url,
            data=json.dumps(self.payloads['model-a']),
            headers=self.headers,
            content_type='application/json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)


class EdgeCaseTests(BaseApiTestCase):
    """Test error scenarios and edge cases."""

    @patch('app.views.Executor')
    @patch('app.utils.get_site_code')
    def test_missing_header(self, mock_site, mock_exec):
        """Request without required header."""
        mock_site.return_value = None
        
        response = self.client.post(
            reverse('endpoint-name', 
                   kwargs={'version': 'v1', 'model': 'model-a'}),
            data=json.dumps(self.payloads['model-a']),
            headers={},  # No X-Custom-Header
            content_type='application/json'
        )
        
        # Your API should handle missing header gracefully
        self.assertIn(response.status_code, [400, 403])

    @patch('app.views.Executor')
    @patch('app.utils.get_site_code')
    def test_invalid_json(self, mock_site, mock_exec):
        """Malformed JSON payload."""
        response = self.client.post(
            reverse('endpoint-name', 
                   kwargs={'version': 'v1', 'model': 'model-a'}),
            data="invalid json{",
            headers=self.headers,
            content_type='application/json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    @patch('app.views.Executor')
    @patch('app.utils.get_site_code')
    def test_executor_exception(self, mock_site, mock_exec):
        """Executor raises exception during processing."""
        mock_exec.return_value.execute.side_effect = \
            Exception("Model failed to load")
        
        response = self.client.post(
            reverse('endpoint-name', 
                   kwargs={'version': 'v1', 'model': 'model-a'}),
            data=json.dumps(self.payloads['model-a']),
            headers=self.headers,
            content_type='application/json'
        )
        
        # Your API should return 500 or custom error response
        self.assertIn(response.status_code, [500])


class ResponseFormatTests(BaseApiTestCase):
    """Test response structure and field types."""

    @patch('app.views.Executor')
    def test_response_required_fields(self, mock_exec):
        """Response contains all required fields."""
        mock_exec.return_value.execute.return_value = [self.expected_response]
        
        response = self.client.post(
            reverse('endpoint-name', 
                   kwargs={'version': 'v1', 'model': 'model-a'}),
            data=json.dumps(self.payloads['model-a']),
            headers=self.headers,
            content_type='application/json'
        )
        
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        required_fields = ['result', 'status', 'metadata']
        for field in required_fields:
            self.assertIn(field, response.data[0])

    @patch('app.views.Executor')
    def test_response_field_types(self, mock_exec):
        """Response fields have correct data types."""
        mock_exec.return_value.execute.return_value = [self.expected_response]
        
        response = self.client.post(
            reverse('endpoint-name', 
                   kwargs={'version': 'v1', 'model': 'model-a'}),
            data=json.dumps(self.payloads['model-a']),
            headers=self.headers,
            content_type='application/json'
        )
        
        data = response.data[0]
        self.assertIsInstance(data['result'], int)
        self.assertIsInstance(data['status'], str)
        self.assertIsInstance(data['metadata'], dict)

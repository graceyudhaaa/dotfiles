# Django & Python Compatibility Matrix

| Django | Min Python | Max Python | Notes |
|--------|-----------|-----------|-------|
| 2.2 LTS | 3.5 | 3.9 | EOL; no 3.10+ |
| 3.0 | 3.6 | 3.9 | Dropped 3.5 |
| 3.1 | 3.6 | 3.9 | No 3.10 support |
| 3.2 LTS | 3.6 | 3.11 | Supports 3.10, 3.11 |
| 4.0 | 3.8 | 3.11 | Dropped 3.6, 3.7 |
| 4.1 | 3.8 | 3.11 | No 3.12 |
| 4.2 LTS | 3.8 | 3.12 | First 3.12 support |
| 5.0 | 3.10 | 3.12 | Dropped 3.8, 3.9 |
| 5.1 | 3.10 | 3.13 | 3.13 support added |
| 5.2 | 3.10 | 3.13 | Current stable |

## Key Rules

1. **Django 2.2 → 3.13:** Not possible. Need Django 4.2+ for 3.12, 5.0+ for 3.13.
2. **Django 4.2 LTS + Python 3.13:** Not supported. Use Django 5.1+.
3. **Django 5.2 + Python 3.13:** Fully supported. (Current session: ✅)
4. **REST Framework:** Version 3.14+ required for Django 5.0+. Check `djangorestframework` changelog.

## Testing After Upgrade

```bash
# 1. Django system checks
python manage.py check

# 2. Collect static files (may reveal asset pipeline issues)
python manage.py collectstatic --noinput --dry-run

# 3. Run migrations
python manage.py migrate --dry-run  # if supported, or just check

# 4. Test key views
python manage.py test --no-header -v2
```

## Common Breaking Changes by Version Jump

### Python 3.7 → 3.13
- **String formatting:** `%` operator still works but f-strings preferred
- **Type hints:** `list[int]` instead of `List[int]` (PEP 585)
- **Collections:** `dict | None` instead of `Optional[dict]` (PEP 604)
- **Stdlib removals:** See `references/python-version-deprecations.md`

### Django 2.2 → 5.2
- **URL patterns:** `re_path()` encouraged over old-style patterns; `path()` preferred
- **Middleware:** Old-style middleware (with `process_*` methods) unsupported in Django 3.0+
- **Class-based views:** `View.dispatch()` signature changed in Django 3.0+
- **Serializers:** DRF 3.14+ required; some fields deprecated

## Signals of Real Incompatibility

Watch for:
1. `ImportError` or `ModuleNotFoundError` at startup
2. Django system check **errors** (not warnings)
3. `AttributeError` in middleware or view dispatch
4. Database migration failures
5. Static file collection errors

## Signals That Are Safe to Ignore

- Redis warnings (environmental)
- Database connection warnings (environmental)
- Third-party library escape-sequence warnings (NLTK, Numba, etc.)
- Deprecation warnings from `django.utils.deprecation` about old-style code (if not in your codebase)

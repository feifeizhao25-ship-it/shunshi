"""Collect endpoint functions from a FastAPI app across router layouts.

FastAPI 0.137 keeps included routers as a tree instead of copying routes onto
the app. FastAPI 0.168.5 then made ``effective_candidates()`` return
``_APIRouteCandidate`` wrappers that have no ``endpoint``. Walking
``app.routes`` and reading ``endpoint`` therefore sees only the four built-in
docs routes, and the domestic-route scans go empty.
"""
from __future__ import annotations


def mounted_endpoints(routes) -> list:
    """Every mounted endpoint function, including routes behind include_router."""
    try:
        from fastapi.routing import iter_route_contexts
    except ImportError:
        iter_route_contexts = None
    if callable(iter_route_contexts):
        found = []
        for context in iter_route_contexts(routes):
            endpoint = getattr(context, "endpoint", None)
            if endpoint is None:
                original = getattr(context, "original_route", None)
                endpoint = getattr(original, "endpoint", None)
            if endpoint is not None:
                found.append(endpoint)
        return found
    return _walk_endpoints(routes)


def mounted_paths(routes) -> set[str]:
    """Every mounted path template, including routes behind include_router."""
    try:
        from fastapi.routing import iter_route_contexts
    except ImportError:
        iter_route_contexts = None
    if callable(iter_route_contexts):
        return {path for context in iter_route_contexts(routes) if (path := getattr(context, "path", None))}
    return {path for route in _walk_routes(routes) if (path := getattr(route, "path", None))}


def _walk_endpoints(routes) -> list:
    found = []
    for route in _walk_routes(routes):
        endpoint = getattr(route, "endpoint", None)
        if endpoint is not None:
            found.append(endpoint)
    return found


def _walk_routes(routes) -> list:
    found = []
    for route in routes:
        nested = getattr(route, "effective_candidates", None)
        if callable(nested):
            found.extend(_walk_routes(nested()))
            continue
        original = getattr(route, "original_route", None)
        if original is not None and getattr(route, "endpoint", None) is None:
            found.extend(_walk_routes([original]))
            continue
        found.append(route)
    return found

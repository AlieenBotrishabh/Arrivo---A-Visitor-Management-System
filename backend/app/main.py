"""Arrivo (Basic) - the FastAPI app for the React website and the Flutter app.

Creates the app, adds the routers and starts the escalation scheduler
(design PDF, section 3). Run from the backend folder:

    uvicorn app.main:app --reload
"""
import logging
from contextlib import asynccontextmanager

from apscheduler.schedulers.background import BackgroundScheduler
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles

from app.config import BACKEND_DIR, settings
from app.core.errors import ServiceError
from app.routers import admin, api, auth, branding, host, manager, portal, reception, reports, security, visits
from app.services.escalation_service import run_escalation_job

logging.basicConfig(level=logging.INFO, format="%(levelname)s:     %(name)s - %(message)s")
logging.getLogger("apscheduler").setLevel(logging.WARNING)


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Run uvicorn with one worker so only one scheduler runs.
    # The row lock in the escalation job keeps it safe even if that changes.
    scheduler = None
    if settings.scheduler_enabled:
        scheduler = BackgroundScheduler()
        scheduler.add_job(run_escalation_job, "interval", seconds=settings.escalation_interval_seconds,
                          max_instances=1, coalesce=True)
        scheduler.start()
    yield
    if scheduler:
        scheduler.shutdown(wait=False)


app = FastAPI(title="Arrivo API", lifespan=lifespan)

# Lets the Flutter app (web builds) call the API from another origin.
# The app signs in with a Bearer token, so no cookies are shared across origins.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.middleware("http")
async def https_and_security_headers(request: Request, call_next):
    """HTTPS redirect (FORCE_HTTPS=true) and standard security headers on every response.

    Only requests that came through the proxy (Render) as plain http are redirected; the proxy's own
    health check, which talks to the container directly, is left alone.
    """
    if settings.force_https and request.headers.get("x-forwarded-proto") == "http":
        return RedirectResponse(str(request.url.replace(scheme="https")), status_code=308)
    response = await call_next(request)
    response.headers.setdefault("X-Content-Type-Options", "nosniff")
    response.headers.setdefault("X-Frame-Options", "DENY")
    response.headers.setdefault("Referrer-Policy", "same-origin")
    # Camera only for this site (QR scanning and visitor photos); no microphone or location.
    response.headers.setdefault("Permissions-Policy", "camera=(self), microphone=(), geolocation=()")
    if settings.force_https:
        response.headers.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
    return response


@app.exception_handler(ServiceError)
async def service_error(request: Request, error: ServiceError):
    return JSONResponse({"detail": error.message}, status_code=error.status)


for router in (auth.router, admin.router, branding.router, host.router, manager.router, reception.router,
               reports.router, security.router, visits.router, portal.router, api.router):
    app.include_router(router)


# ---------------------------------------------------------------- the website
# When the React site has been built (frontend/dist, done by the Dockerfile), serve it from here too,
# so the API, the website and the links in emails all share one address.
WEBSITE = BACKEND_DIR.parent / "frontend" / "dist"

if (WEBSITE / "index.html").exists():
    app.mount("/assets", StaticFiles(directory=WEBSITE / "assets"), name="assets")

    @app.get("/{path:path}", include_in_schema=False)
    def website(path: str):
        if path.startswith("api/"):
            raise ServiceError("Not found.", 404)
        file = (WEBSITE / path).resolve()
        if path and file.is_file() and WEBSITE.resolve() in file.parents:
            return FileResponse(file)  # e.g. favicon.ico
        return FileResponse(WEBSITE / "index.html")  # React Router handles /login, /portal/..., etc.

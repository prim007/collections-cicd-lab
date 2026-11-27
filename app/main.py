import os

from fastapi import FastAPI, HTTPException
from sqlalchemy import create_engine, text
from sqlalchemy.exc import SQLAlchemyError

APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
DATABASE_URL = os.getenv("DATABASE_URL")

app = FastAPI(
    title="Collections API - CI/CD Lab",
    version=APP_VERSION,
    description="A tiny FastAPI service for practising automated deployments.",
)


def get_engine():
    """Create a database engine only when a database URL is configured."""
    if not DATABASE_URL:
        return None
    return create_engine(DATABASE_URL, pool_pre_ping=True)


@app.get("/")
def home():
    return {
        "message": "Collections API is running",
        "version": APP_VERSION,
    }


@app.get("/health")
def health():
    """Health endpoint used by the CodeDeploy validation script."""
    if not DATABASE_URL:
        return {"status": "ok", "version": APP_VERSION, "database": "not-configured"}

    engine = get_engine()
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
        return {"status": "ok", "version": APP_VERSION, "database": "connected"}
    except SQLAlchemyError as exc:
        raise HTTPException(status_code=503, detail="Database connection failed") from exc
    finally:
        engine.dispose()

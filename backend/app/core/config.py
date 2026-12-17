from pathlib import Path
import os

from dotenv import load_dotenv


# Load environment variables from backend/.env
BACKEND_DIR = Path(__file__).resolve().parents[2]
load_dotenv(BACKEND_DIR / ".env")


class Settings:
    APP_NAME: str = os.getenv("APP_NAME", "Code & Chaos API")
    APP_VERSION: str = os.getenv("APP_VERSION", "0.1.0")
    ENVIRONMENT: str = os.getenv("ENVIRONMENT", "development")
    API_V1_PREFIX: str = os.getenv("API_V1_PREFIX", "/api/v1")

    # Supabase configuration (optional until connected)
    SUPABASE_URL: str | None = os.getenv("SUPABASE_URL")
    SUPABASE_PUBLISHABLE_KEY: str | None = os.getenv(
        "SUPABASE_PUBLISHABLE_KEY"
    )
    SUPABASE_JWT_SECRET: str | None = os.getenv("SUPABASE_JWT_SECRET")


settings = Settings()

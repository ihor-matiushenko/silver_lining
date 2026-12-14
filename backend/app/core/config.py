import os
from pydantic_settings import BaseSettings, SettingsConfigDict

# ⚙️ Application Settings loaded automatically from environment variables / .env file
class Settings(BaseSettings):
    APP_NAME: str = "Silver Lining AI Backend"
    ENVIRONMENT: str = "development"
    
    # 🐘 Generic PostgreSQL Database Connection URL (Overridden by .env)
    DATABASE_URL: str = "postgresql://postgres:postgres@127.0.0.1:5432/silver_lining"
    
    # 🔐 Supabase / Auth JWT Secret Key (Minimum 32 bytes for HS256 security)
    SUPABASE_JWT_SECRET: str = "dev-secret-key-must-be-at-least-32-bytes-long-for-jwt-security"
    SUPABASE_URL: str = "https://qkwwcffgihsdpvruzpbw.supabase.co"
    SUPABASE_SERVICE_ROLE_KEY: str = ""
    
    # 🛡️ Guest Rate Limit Settings (Configurable via .env, default 5 reframings / day)
    GUEST_DAILY_LIMIT: int = 5
    
    # 🤖 AI Provider Strategy Configuration ("ollama" or "gemini")
    LLM_PROVIDER: str = "ollama"
    
    # Local Ollama Settings
    OLLAMA_URL: str = "http://localhost:11434/api/generate"
    OLLAMA_MODEL: str = "qwen3-vl:8b"
    
    # Google Gemini Settings
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-1.5-flash"

    # 🛡️ Authorized Support Staff Review Token & Report Retention Policy
    SUPPORT_ADMIN_TOKEN: str = "dev-support-admin-token-change-in-prod"
    REPORT_RETENTION_DAYS: int = 90

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore"
    )

# Global singleton settings instance
settings = Settings()

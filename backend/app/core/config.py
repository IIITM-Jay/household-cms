from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    APP_NAME: str = "Household Complaint Management API"
    SECRET_KEY: str = "dev-secret-key"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60
    DATABASE_URL: str = "sqlite:///./cms.db"

    class Config:
        env_file = ".env"

settings = Settings()

"""Runtime settings, read from environment variables.

Every setting the application uses is listed here, so it is easy to see
what an environment must provide.
"""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    database_url: str
    db_pool_size: int
    aws_region: str
    aws_endpoint_url: str | None  # set only for local emulators
    queue_url: str
    export_bucket: str


def load_settings() -> Settings:
    return Settings(
        database_url=os.environ["DATABASE_URL"],
        db_pool_size=int(os.environ.get("DB_POOL_SIZE", "5")),
        aws_region=os.environ.get("AWS_REGION", "eu-central-1"),
        aws_endpoint_url=os.environ.get("AWS_ENDPOINT_URL") or None,
        queue_url=os.environ["QUEUE_URL"],
        export_bucket=os.environ["EXPORT_BUCKET"],
    )

"""Connections to the managed resources: database pool, queue and object storage."""

import json

import boto3
from botocore.config import Config
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

from app.config import Settings


def make_pool(settings: Settings) -> ConnectionPool:
    # Every running process (each API instance, each worker) opens its own pool.
    # All pools share the database's connection limit.
    return ConnectionPool(
        settings.database_url,
        min_size=1,
        max_size=settings.db_pool_size,
        kwargs={"row_factory": dict_row},
        open=True,
    )


def _client(service: str, settings: Settings):
    # Emulators are reached by one host name, so S3 must use path-style URLs
    # (http://host/bucket/key) instead of bucket.host.
    config = Config(s3={"addressing_style": "path"}) if settings.aws_endpoint_url else None
    return boto3.client(service, region_name=settings.aws_region, endpoint_url=settings.aws_endpoint_url, config=config)


class Queue:
    def __init__(self, settings: Settings):
        self._sqs = _client("sqs", settings)
        self._url = settings.queue_url

    def send(self, message: dict) -> None:
        self._sqs.send_message(QueueUrl=self._url, MessageBody=json.dumps(message))

    def check(self) -> None:
        """Raises if the queue cannot be reached with this process's credentials."""
        self._sqs.get_queue_attributes(QueueUrl=self._url, AttributeNames=["QueueArn"])

    def receive(self, wait_seconds: int = 10) -> list[dict]:
        response = self._sqs.receive_message(QueueUrl=self._url, MaxNumberOfMessages=1, WaitTimeSeconds=wait_seconds)
        return response.get("Messages", [])

    def delete(self, receipt_handle: str) -> None:
        self._sqs.delete_message(QueueUrl=self._url, ReceiptHandle=receipt_handle)


class Storage:
    def __init__(self, settings: Settings):
        self._s3 = _client("s3", settings)
        self._bucket = settings.export_bucket

    def put_text(self, key: str, text: str) -> None:
        self._s3.put_object(Bucket=self._bucket, Key=key, Body=text.encode(), ContentType="text/csv")

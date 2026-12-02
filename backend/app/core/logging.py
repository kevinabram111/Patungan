"""Console logging, plus optional JSON-lines request logs for building evaluation data."""
import json
import logging
from datetime import datetime, timezone
from pathlib import Path


def setup_logging(level: int = logging.INFO) -> None:
    logging.basicConfig(level=level, format="%(asctime)s %(levelname)s %(name)s: %(message)s")


class RequestLog:
    """Appends one JSON object per reading to logs/readings-YYYY-MM-DD.jsonl. Off unless LOG_REQUESTS=true."""

    def __init__(self, enabled: bool, folder: str):
        self.enabled = enabled
        self.folder = Path(folder)

    def write(self, record: dict) -> None:
        if not self.enabled:
            return
        self.folder.mkdir(parents=True, exist_ok=True)
        now = datetime.now(timezone.utc)
        path = self.folder / f"readings-{now:%Y-%m-%d}.jsonl"
        with path.open("a", encoding="utf-8") as f:
            f.write(json.dumps({"at": now.isoformat(), **record}, ensure_ascii=False) + "\n")

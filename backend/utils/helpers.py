"""
utils/helpers.py - General-purpose helper functions
"""
from bson import ObjectId
from datetime import datetime
import json


def serialize_doc(doc: dict) -> dict:
    """
    Convert a MongoDB document to a JSON-serializable dict.
    Handles ObjectId and datetime fields automatically.
    """
    if doc is None:
        return {}
    result = {}
    for key, value in doc.items():
        if isinstance(value, ObjectId):
            result[key] = str(value)
        elif isinstance(value, datetime):
            result[key] = value.isoformat()
        elif isinstance(value, list):
            result[key] = [serialize_doc(v) if isinstance(v, dict) else v for v in value]
        elif isinstance(value, dict):
            result[key] = serialize_doc(value)
        else:
            result[key] = value
    return result


def serialize_list(docs: list) -> list:
    """Serialize a list of MongoDB documents."""
    return [serialize_doc(d) for d in docs]


def success_response(data=None, message: str = "Success", status: int = 200) -> tuple:
    """Standard success response format."""
    payload = {"status": "success", "message": message}
    if data is not None:
        payload["data"] = data
    return payload, status


def error_response(message: str = "An error occurred", status: int = 400) -> tuple:
    """Standard error response format."""
    return {"status": "error", "message": message}, status

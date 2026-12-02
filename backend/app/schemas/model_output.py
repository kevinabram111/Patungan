"""What the model itself must produce, passed to Ollama as a JSON schema (structured output).

This is kept separate from the API contract: every field here is required, and text fields use "" for "none".
Local grammars handle "" more reliably than nulls, and ReadingService turns this into the cleaner API shape.
"""
from pydantic import BaseModel, Field


class ModelItem(BaseModel):
    name: str = Field(description="Item name only, without price, quantity or notes. If the chat lists a menu, "
                                  "use the menu name, e.g. nasgor becomes Nasi goreng")
    quantity: int = Field(description="How many. 1 when not stated. Number words count: dua is 2")
    priceText: str = Field(description="This item's price exactly as written. Empty string when the line gives no price")
    priceIsForAllUnits: bool = Field(description="True only when the price covers all units together")
    forNames: list[str] = Field(description="Names written in this line that the item is for. "
                                            "Empty when the sender orders for themselves")


class ModelLine(BaseModel):
    line: int
    items: list[ModelItem] = Field(description="Food or drinks newly ordered in this line. Empty for chit-chat, "
                                               "questions, fees, subtotals, totals and headers")
    cancels: list[str] = Field(description="Items this line cancels")
    sameAs: str = Field(description="When the line copies another person's order, that person's name. "
                                    "Otherwise empty string")


class ModelReading(BaseModel):
    lines: list[ModelLine] = Field(description="One entry for every numbered line, in order")


def _inline_refs(schema: dict) -> dict:
    """Replace $ref/$defs with the definitions themselves: the same flat shape the test kit used with Ollama."""
    defs = schema.get("$defs", {})

    def walk(node):
        if isinstance(node, dict):
            if "$ref" in node:
                return walk(defs[node["$ref"].split("/")[-1]])
            return {k: walk(v) for k, v in node.items() if k not in ("$defs", "title")}
        if isinstance(node, list):
            return [walk(v) for v in node]
        return node

    return walk(schema)


MODEL_SCHEMA: dict = _inline_refs(ModelReading.model_json_schema())

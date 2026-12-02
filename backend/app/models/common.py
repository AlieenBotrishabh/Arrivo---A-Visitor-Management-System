"""Column types shared by the models (match sql/schema.sql)."""
from sqlalchemy import DateTime, text
from sqlalchemy.dialects.mysql import BIGINT, INTEGER
from sqlalchemy.orm import mapped_column

UInt = INTEGER(unsigned=True)
UBigInt = BIGINT(unsigned=True)


def created_at_column():
    return mapped_column(DateTime, server_default=text("CURRENT_TIMESTAMP"))


def updated_at_column():
    return mapped_column(DateTime, server_default=text("CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP"))

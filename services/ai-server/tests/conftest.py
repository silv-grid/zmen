"""Test-wide environment setup.

`pytest.ini` sets `REQUIRE_API_KEY` through the pytest-env plugin, but a
conftest runs before any test module is imported and needs no plugin, so the
suite behaves the same whether or not pytest-env is installed.
"""

import os

os.environ["REQUIRE_API_KEY"] = "false"

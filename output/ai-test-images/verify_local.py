"""Upload fixtures only to localhost and save observed server responses."""
import http.client
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent
in_process = '--in-process' in sys.argv
client = None
if in_process:
    import os
    os.environ['REQUIRE_API_KEY'] = 'false'
    sys.path.insert(0, str(ROOT.parents[1] / 'services' / 'ai-server'))
    from fastapi.testclient import TestClient
    from app.main import app
    client = TestClient(app)

results = {}
for path in sorted(ROOT.glob('*.png')):
    endpoint = 'detect-ph' if path.name.startswith('ph-') else 'sperm-count'
    boundary = 'zmen-local-test-fixture'
    body = (
        f'--{boundary}\r\nContent-Disposition: form-data; name="file"; '
        f'filename="{path.name}"\r\nContent-Type: image/png\r\n\r\n'
    ).encode() + path.read_bytes() + f'\r\n--{boundary}--\r\n'.encode()
    if client:
        response = client.post(f'/zmen-pro/{endpoint}/', files={
            'file': (path.name, path.read_bytes(), 'image/png'),
        })
        status, data = response.status_code, response.json()
    else:
        conn = http.client.HTTPConnection('127.0.0.1', 8000, timeout=90)
        conn.request('POST', f'/zmen-pro/{endpoint}/', body, {
            'Content-Type': f'multipart/form-data; boundary={boundary}',
        })
        response = conn.getresponse()
        status, data = response.status, json.loads(response.read())
        conn.close()
    results[path.name] = {'status': status, 'response': data}
    print(path.name, status, json.dumps(data))

report = 'in-process-results.json' if in_process else 'observed-results.json'
(ROOT / report).write_text(json.dumps(results, indent=2) + '\n')
for name, result in results.items():
    assert result['status'] == 200, (name, result)
    if name.startswith('ph-'):
        expected = name.removeprefix('ph-').removesuffix('.png')
        actual = result['response']['ph_level']
        assert ('Unknown' in actual if expected == 'unknown' else actual == expected), (name, actual)

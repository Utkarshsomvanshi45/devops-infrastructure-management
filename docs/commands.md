
## 2. Application Development and Testing

### Environment
- Operating System: Ubuntu on WSL
- Python: 3.12.3
- Flask: 3.1.3
- Werkzeug: 3.1.9

### Application startup

Command:
```bash
python app/app.py
```

Observed result:
- Flask development server started successfully.
- Listening on `0.0.0.0:5000`.
- Local URL: `http://127.0.0.1:5000`.
- WSL network URL: `http://172.31.217.12:5000`.

### Health endpoint test

Command:
```bash
curl http://127.0.0.1:5000/health
```

Actual output:
```json
{"application":"InfraMonitor","status":"healthy","version":"1.0"}
```

Result: Passed. The application returned its health information successfully.

### Homepage HTTP test

Command:
```bash
curl -I http://127.0.0.1:5000/
```

Actual output:
```text
HTTP/1.1 200 OK
Server: Werkzeug/3.1.9 Python/3.12.3
Content-Type: text/html; charset=utf-8
```

Result: Passed. The homepage returned HTTP 200 OK.

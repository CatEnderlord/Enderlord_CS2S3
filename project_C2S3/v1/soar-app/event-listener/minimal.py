#!/usr/bin/env python3
"""
Minimal health check server - NO DEPENDENCIES
"""

from http.server import HTTPServer, BaseHTTPRequestHandler
import sys

class MinimalHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/health':
            self.send_response(200)
            self.send_header('Content-Type', 'text/plain')
            self.end_headers()
            self.wfile.write(b'OK')
        else:
            self.send_response(404)
            self.end_headers()
    
    def log_message(self, *args):
        pass  # Silent

if __name__ == '__main__':
    try:
        print("Starting minimal server on 0.0.0.0:8000")
        server = HTTPServer(('0.0.0.0', 8000), MinimalHandler)
        print("Server listening for requests...")
        server.serve_forever()
    except Exception as e:
        print(f"ERROR: {e}")
        sys.exit(1)

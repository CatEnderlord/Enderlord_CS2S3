#!/usr/bin/env python3
"""
Grafana Failed Auth Handler for SOAR Event Listener
Receives failed authentication events from Grafana and records them for analysis.
"""

import json


class GrafanaFailedAuthHandler:
    """Handles Grafana failed authentication events"""
    
    @staticmethod
    def handle_failed_auth(request_data):
        """
        Process Grafana failed auth event from POST /grafana/failed-auth
        
        Expected payload:
        {
            "ip_address": "192.168.1.100",
            "username": "admin",
            "timestamp": "2026-03-31T10:15:30Z",
            "reason": "invalid_password" or "user_not_found"
        }
        """
        try:
            event = {
                'type': 'grafana_failed_auth',
                'ip_address': request_data.get('ip_address'),
                'username': request_data.get('username', 'unknown'),
                'service': 'grafana',
                'reason': request_data.get('reason', 'authentication_failed'),
                'timestamp': request_data.get('timestamp'),
                'source': 'grafana'
            }
            
            # Validation
            if not event['ip_address']:
                raise ValueError("ip_address is required")
            
            return event
        except Exception as e:
            raise ValueError(f"Invalid Grafana failed auth event: {str(e)}")


# Usage in event-listener main.py:
# Add this to the EventListenerHandler routes:
#
# elif self.path == '/grafana/failed-auth':
#     event = GrafanaFailedAuthHandler.handle_failed_auth(body_json)
#     event_queue.put(event)

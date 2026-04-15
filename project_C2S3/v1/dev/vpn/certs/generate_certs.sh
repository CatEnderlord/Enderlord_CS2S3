
#!/bin/bash

# CA
openssl genrsa -out ca/ca.key 2048
openssl req -new -x509 -days 365 -key ca/ca.key -out ca/ca.crt -config ca/ca.conf

# Server
openssl genrsa -out server/server.key 2048
openssl req -new -key server/server.key -out server/server.csr -config server/server.conf
openssl x509 -req -days 365 -in server/server.csr -CA ca/ca.crt -CAkey ca/ca.key -CAcreateserial -out server/server.crt

# Client
openssl genrsa -out client/client.key 2048
openssl req -new -key client/client.key -out client/client.csr -config client/client.conf
openssl x509 -req -days 365 -in client/client.csr -CA ca/ca.crt -CAkey ca/ca.key -CAcreateserial -out client/client.crt

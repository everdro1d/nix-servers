#!/usr/bin/env bash

# --- 2. Intermediate CA Configuration ---
cat << 'EOF' > intermediate-ca.cnf
[ req ]
distinguished_name = req_distinguished_name
prompt = no

[ req_distinguished_name ]
CN = Polaris Edge Intermediate CA
O = Polaris Infrastructure - dro1d Systems

[ v3_intermediate_ca ]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:true, pathlen:0
keyUsage = critical, digitalSignature, cRLSign, keyCertSign
crlDistributionPoints = URI:http://ca.srv
nameConstraints = critical, permitted;DNS:srv
EOF

# Generate Intermediate Key & CSR
openssl ecparam -name prime256v1 -genkey -noout -out srv-intermediate-ca.key
openssl req -new -sha256 \
  -key srv-intermediate-ca.key \
  -out srv-intermediate-ca.csr \
  -config intermediate-ca.cnf

# Sign Intermediate Certificate with Root CA (5 years)
openssl x509 -req -sha256 -days 1825 \
  -in srv-intermediate-ca.csr \
  -CA srv-root-ca.crt \
  -CAkey srv-root-ca.key \
  -CAcreateserial \
  -out srv-intermediate-ca.crt \
  -extfile intermediate-ca.cnf \
  -extensions v3_intermediate_ca

# Clean up temporary configs and CSR
rm intermediate-ca.cnf srv-intermediate-ca.csr srv-root-ca.srl

# Verify Certificate Chain
openssl verify -CAfile srv-root-ca.crt srv-intermediate-ca.crt

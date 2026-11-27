#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${TLS_KEYSTORE_PASSWORD:?Укажите TLS_KEYSTORE_PASSWORD в переменных окружения}"
: "${STUDENT_CA_PASSWORD:?Укажите STUDENT_CA_PASSWORD в переменных окружения}"
KEYTOOL="${KEYTOOL:-keytool}"
CA=certs/private
mkdir -p "$CA"
chmod 700 "$CA"
if [[ -e "$CA/parking-server.p12" || -e "$CA/student-ca.p12" ]]; then
  echo 'Хранилища уже существуют; сохраните их и удалите вручную перед повторным выпуском.' >&2
  exit 1
fi
# Преподавательский ключ публичен и предназначен исключительно для лабораторной.
export COURSE_CA_PASSWORD=courseCAPass
"$KEYTOOL" -exportcert -rfc -alias courseca -keystore certs/course-issuing-ca.p12 -storetype PKCS12 -storepass:env COURSE_CA_PASSWORD -file certs/course-issuing-ca.crt
"$KEYTOOL" -genkeypair -alias student-ca -keyalg RSA -keysize 3072 -sigalg SHA256withRSA -validity 40 -storetype PKCS12 -keystore "$CA/student-ca.p12" -storepass:env STUDENT_CA_PASSWORD -dname 'CN=Kunitsyna 1БКС24003 Parking Intermediate CA, OU=Student, O=RBPO, C=RU'
"$KEYTOOL" -certreq -alias student-ca -keystore "$CA/student-ca.p12" -storepass:env STUDENT_CA_PASSWORD -file "$CA/student-ca.csr"
"$KEYTOOL" -gencert -rfc -alias courseca -keystore certs/course-issuing-ca.p12 -storepass:env COURSE_CA_PASSWORD -infile "$CA/student-ca.csr" -outfile certs/student-ca.crt -validity 40 -ext 'bc:critical=ca:true,pathlen:0' -ext 'ku:critical=keyCertSign,cRLSign'
"$KEYTOOL" -importcert -noprompt -alias course-root -file certs/course-root-ca.crt -keystore "$CA/student-ca.p12" -storepass:env STUDENT_CA_PASSWORD
"$KEYTOOL" -importcert -noprompt -alias course-issuing -file certs/course-issuing-ca.crt -keystore "$CA/student-ca.p12" -storepass:env STUDENT_CA_PASSWORD
"$KEYTOOL" -importcert -noprompt -alias student-ca -file certs/student-ca.crt -keystore "$CA/student-ca.p12" -storepass:env STUDENT_CA_PASSWORD
"$KEYTOOL" -genkeypair -alias parking-server -keyalg RSA -keysize 2048 -sigalg SHA256withRSA -validity 35 -storetype PKCS12 -keystore "$CA/parking-server.p12" -storepass:env TLS_KEYSTORE_PASSWORD -dname 'CN=localhost, OU=1БКС24003, O=Kunitsyna Parking, C=RU' -ext 'SAN=dns:localhost,ip:127.0.0.1'
"$KEYTOOL" -certreq -alias parking-server -keystore "$CA/parking-server.p12" -storepass:env TLS_KEYSTORE_PASSWORD -file "$CA/parking-server.csr"
"$KEYTOOL" -gencert -rfc -alias student-ca -keystore "$CA/student-ca.p12" -storepass:env STUDENT_CA_PASSWORD -infile "$CA/parking-server.csr" -outfile certs/parking-server.crt -validity 35 -ext 'bc:critical=ca:false' -ext 'ku:critical=digitalSignature,keyEncipherment' -ext 'eku=serverAuth' -ext 'san=dns:localhost,ip:127.0.0.1'
"$KEYTOOL" -importcert -noprompt -alias course-root -file certs/course-root-ca.crt -keystore "$CA/parking-server.p12" -storepass:env TLS_KEYSTORE_PASSWORD
"$KEYTOOL" -importcert -noprompt -alias course-issuing -file certs/course-issuing-ca.crt -keystore "$CA/parking-server.p12" -storepass:env TLS_KEYSTORE_PASSWORD
"$KEYTOOL" -importcert -noprompt -alias student-issuer -file certs/student-ca.crt -keystore "$CA/parking-server.p12" -storepass:env TLS_KEYSTORE_PASSWORD
"$KEYTOOL" -importcert -noprompt -alias parking-server -file certs/parking-server.crt -keystore "$CA/parking-server.p12" -storepass:env TLS_KEYSTORE_PASSWORD
chmod 600 "$CA"/*.p12 "$CA"/*.csr
printf 'Готово: цепочка и серверное хранилище созданы.\n'

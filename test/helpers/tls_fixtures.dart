/// TLS fixtures for the certificate pinning tests.
///
/// Two self-signed EC P-256 certificates for `localhost` / `127.0.0.1`, valid
/// for 100 years, with their private keys and SPKI pins. These keys protect
/// nothing: they only serve a test server bound to 127.0.0.1. Never use them
/// anywhere else.
///
/// Generated once with (repeat with `other` for the second pair):
///
/// ```sh
/// openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
///   -keyout good.key.pem -out good.cert.pem -days 36500 -subj "/CN=localhost" \
///   -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
/// openssl x509 -in good.cert.pem -pubkey -noout | openssl pkey -pubin \
///   -outform der | openssl dgst -sha256 -binary | base64
/// ```
library;

const String goodCertPem = '''
-----BEGIN CERTIFICATE-----
MIIBmzCCAUGgAwIBAgIUfk3z4k9hleXU2LuUTVnKJbxtZckwCgYIKoZIzj0EAwIw
FDESMBAGA1UEAwwJbG9jYWxob3N0MCAXDTI2MTIxMTA3MDAxN1oYDzIxMjYxMTE3
MDcwMDE3WjAUMRIwEAYDVQQDDAlsb2NhbGhvc3QwWTATBgcqhkjOPQIBBggqhkjO
PQMBBwNCAAQkt3IXBm93UAUit48Xast3d2W5DqMku165QSGSDwj6Rt2Ls5RyrNMa
tmHkzHIutkg2B44m+S2hjd5GMbamtH+Fo28wbTAdBgNVHQ4EFgQU0Qj/7r5xiYko
VbwH0FNmrzW6YjUwHwYDVR0jBBgwFoAU0Qj/7r5xiYkoVbwH0FNmrzW6YjUwDwYD
VR0TAQH/BAUwAwEB/zAaBgNVHREEEzARgglsb2NhbGhvc3SHBH8AAAEwCgYIKoZI
zj0EAwIDSAAwRQIgEPINHwos/AiK1yEvistK2EWHIShfYpn/ISqVkezKflwCIQCq
i+LxkczsdSM1T0BxBrtCdmPsbt+CdGVMpQ3DHdXgDA==
-----END CERTIFICATE-----
''';

const String goodKeyPem = '''
-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgGfFfP3xOU/W5FSjm
uazQPyPYB5TaNz94UG067afkXtehRANCAAQkt3IXBm93UAUit48Xast3d2W5DqMk
u165QSGSDwj6Rt2Ls5RyrNMatmHkzHIutkg2B44m+S2hjd5GMbamtH+F
-----END PRIVATE KEY-----
''';

/// base64(SHA-256(SubjectPublicKeyInfo)) of [goodCertPem].
const String goodPin = 'GnboKYMlMFVYZZiL+EcQ8Y5NtOv/lBhnZQf7+WwpC5Q=';

const String otherCertPem = '''
-----BEGIN CERTIFICATE-----
MIIBmzCCAUGgAwIBAgIUeWi3SCwwWiRn14S4NMd+HxNXB6kwCgYIKoZIzj0EAwIw
FDESMBAGA1UEAwwJbG9jYWxob3N0MCAXDTI2MTIxMTA3MDAxN1oYDzIxMjYxMTE3
MDcwMDE3WjAUMRIwEAYDVQQDDAlsb2NhbGhvc3QwWTATBgcqhkjOPQIBBggqhkjO
PQMBBwNCAASAx6AFKjCIFGewmdXaxoaQ21URhC5zQdLjQucmyImyKfqadVwIPuNg
FU2nsFDE6bUWY5P8WB2xqg6AYukLOwp+o28wbTAdBgNVHQ4EFgQU2J3KJYuOwVtq
B6zaHF9559WehEQwHwYDVR0jBBgwFoAU2J3KJYuOwVtqB6zaHF9559WehEQwDwYD
VR0TAQH/BAUwAwEB/zAaBgNVHREEEzARgglsb2NhbGhvc3SHBH8AAAEwCgYIKoZI
zj0EAwIDSAAwRQIgE4zUM+tox3+FV1weekb6ClUCgrwJ1AYf5GgszUT40EcCIQCn
2Irciy161i9FWCFwiqbDAMm6iuwY/6nh5gx0FT2PHQ==
-----END CERTIFICATE-----
''';

const String otherKeyPem = '''
-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgXiVcSktBTHtJ0vLr
B0Bd8g5dwiUV6BAVVajGXDrN3vyhRANCAASAx6AFKjCIFGewmdXaxoaQ21URhC5z
QdLjQucmyImyKfqadVwIPuNgFU2nsFDE6bUWY5P8WB2xqg6AYukLOwp+
-----END PRIVATE KEY-----
''';

/// base64(SHA-256(SubjectPublicKeyInfo)) of [otherCertPem].
const String otherPin = 'coZQ733jJL+6AG1oYN370kI4xJ1/5FuG1DGX/VP/qvs=';

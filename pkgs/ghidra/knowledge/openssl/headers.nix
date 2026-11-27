# OpenSSL 3 public APIs, including default-enabled deprecated declarations
# Generate each target's configuration and public templates upstream, without
# compiling libcrypto/libssl or importing internal implementation headers
{
  lib,
  callPackage,
  runCommand,
  llvmPackages,
  perl,
  gnumake,
  openssl,
}:
assert lib.versions.major openssl.version == "3";
let
  profiles = {
    windows-x86 = {
      target = "mingw";
      triple = "i686-w64-windows-gnu";
    };
    windows-x86_64 = {
      target = "mingw64";
      triple = "x86_64-w64-windows-gnu";
    };
    linux-x86_64 = {
      target = "linux-x86_64";
      triple = "x86_64-unknown-linux-gnu";
    };
    linux-aarch64 = {
      target = "linux-aarch64";
      triple = "aarch64-unknown-linux-gnu";
    };
    macos-x86_64 = {
      target = "darwin64-x86_64-cc";
      triple = "x86_64-apple-macosx10.9";
    };
    macos-aarch64 = {
      target = "darwin64-arm64-cc";
      triple = "arm64-apple-macosx11";
    };
  };
  headers =
    runCommand "ghidra-openssl3-source-headers-${openssl.version}"
      {
        nativeBuildInputs = [
          perl
          gnumake
          llvmPackages.clang-unwrapped
        ];
      }
      ''
        mkdir source
        tar -xf ${openssl.src} --strip-components=1 -C source
        source="$PWD/source"
        generatedHeaders=()
        for template in "$source"/include/openssl/*.h.in; do
          header="''${template##*/}"
          generatedHeaders+=("include/openssl/''${header%.in}")
        done
        mkdir -p "$out"
        cp "$source/LICENSE.txt" "$out/"
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (profile: config: ''
            mkdir ${lib.escapeShellArg profile}
            pushd ${lib.escapeShellArg profile}
            # Official MinGW targets retain the Windows LLP64 BN configuration
            # Explicit compiler targets keep Configure probes off the build host
            perl "$source/Configure" ${lib.escapeShellArg config.target} \
              ${lib.escapeShellArg "CC=clang --target=${config.triple}"} \
              no-makedepend
            # These exact make targets run only the public header generators
            make "''${generatedHeaders[@]}"
            mkdir -p "$out/${profile}/openssl"
            cp "$source"/include/openssl/*.h "$out/${profile}/openssl/"
            cp include/openssl/*.h "$out/${profile}/openssl/"
            popd
          '') profiles
        )}
      '';
  publicPrefixes = [
    "ACCESS_DESCRIPTION"
    "ADMISSIONS"
    "ADMISSION_SYNTAX"
    "AES"
    "ASN1"
    "ASIdentifierChoice"
    "ASIdentifiers"
    "ASIdOrRange"
    "ASRange"
    "ASYNC"
    "AUTHORITY_INFO_ACCESS"
    "AUTHORITY_KEYID"
    "BASIC_CONSTRAINTS"
    "BF_"
    "BIO"
    "BN_"
    "BIGNUM"
    "BUF_"
    "CAMELLIA"
    "CAST"
    "CERTIFICATEPOLICIES"
    "CMAC"
    "CMS"
    "COMP"
    "CONF"
    "CRL_DIST_POINTS"
    "CRYPTO"
    "CTLOG"
    "CT_POLICY"
    "DES"
    "DH"
    "DIRECTORYSTRING"
    "DISPLAYTEXT"
    "DIST_POINT"
    "DSA"
    "DTLS"
    "ECDH"
    "ECDSA"
    "ECPARAMETERS"
    "ECPKPARAMETERS"
    "EC_"
    "EDIPARTYNAME"
    "ENGINE"
    "ERR"
    "ESS"
    "EVP"
    "EXTENDED_KEY_USAGE"
    "GENERAL_NAME"
    "GEN_SESSION_CB"
    "HMAC"
    "IDEA"
    "IPAddr"
    "ISSUING_DIST_POINT"
    "MD4"
    "MD5"
    "MDC2"
    "NAMING_AUTHORITY"
    "NAME_CONSTRAINTS"
    "NCONF"
    "NETSCAPE"
    "NOTICEREF"
    "OBJ_"
    "OCSP"
    "OPENSSL"
    "OSSL"
    "OTHERNAME"
    "OpenSSL"
    "PBE2PARAM"
    "PBEPARAM"
    "PBKDF2PARAM"
    "PEM"
    "PKCS12"
    "PKCS5"
    "PKCS7"
    "PKCS8"
    "PKEY_USAGE_PERIOD"
    "POLICY"
    "PROFESSION_INFO"
    "PROXY"
    "RAND"
    "RC2"
    "RC4"
    "RC5"
    "RIPEMD"
    "RSA"
    "SCT"
    "SEED"
    "SHA"
    "SMIME"
    "SRP"
    "SRTP"
    "SSL"
    "SXNET"
    "TLS"
    "TS_"
    "TXT_DB"
    "UI_"
    "USERNOTICE"
    "WHIRLPOOL"
    "X509"
    "UTF8_"
    "_CONF_"
    "a2d_"
    "a2i_"
    "a2s_"
    "b2i_"
    "c2i_"
    "d2i_"
    "i2a_"
    "i2b_"
    "i2c_"
    "i2d_"
    "i2o_"
    "i2s_"
    "o2i_"
    "s2i_"
    "v2i_"
  ];
in
callPackage ../api/headers.nix {
  name = "openssl3";
  inherit headers;
  perTargetHeaders = true;
  includes = map (header: "openssl/${header}.h") [
    "ssl"
    "crypto"
    "evp"
    "bio"
    "x509"
    "x509v3"
    "x509_vfy"
    "x509_acert"
    "err"
    "pem"
    "pkcs7"
    "pkcs12"
    "cms"
    "ocsp"
    "ts"
    "ct"
    "conf"
    "conf_api"
    "engine"
    "rand"
    "rsa"
    "dsa"
    "dh"
    "ec"
    "aes"
    "des"
    "blowfish"
    "camellia"
    "cast"
    "cmac"
    "hmac"
    "idea"
    "md4"
    "md5"
    "mdc2"
    "modes"
    "rc2"
    "rc4"
    "rc5"
    "ripemd"
    "seed"
    "sha"
    "whrlpool"
    "bn"
    "asn1"
    "asn1t"
    "objects"
    "provider"
    "core"
    "core_dispatch"
    "core_names"
    "params"
    "param_build"
    "encoder"
    "decoder"
    "store"
    "kdf"
    "async"
    "buffer"
    "lhash"
    "stack"
    "srp"
    "srtp"
    "ui"
    "txt_db"
    "comp"
    "trace"
    "self_test"
    "thread"
    "quic"
    "hpke"
    "ml_kem"
    "cmp"
    "crmf"
    "ess"
    "http"
  ];
  functionPrefixes = publicPrefixes;
  typePrefixes = publicPrefixes ++ [
    "CCM128"
    "GCM128"
    "OCB128"
    "XTS128"
    "bio_info_cb"
    "block128_f"
    "cbc128_f"
    "ccm128_f"
    "ctr128_f"
    "custom_ext_"
    "dyn_"
    "dynamic_"
    "ecb128_f"
    "ocb128_f"
    "ossl_"
    "pem_"
    "point_conversion_form_t"
    "ssl_"
    "tls_"
  ];
  requiredFunctions = [
    "OPENSSL_init_ssl"
    "OPENSSL_init_crypto"
    "OpenSSL_version"
    "TLS_method"
    "SSL_CTX_new"
    "SSL_CTX_free"
    "SSL_CTX_set_verify"
    "SSL_CTX_set_alpn_select_cb"
    "SSL_new"
    "SSL_connect"
    "SSL_accept"
    "SSL_read_ex"
    "SSL_write_ex"
    "SSL_get_error"
    "SSL_free"
    "EVP_MD_CTX_new"
    "EVP_DigestInit_ex"
    "EVP_DigestUpdate"
    "EVP_DigestFinal_ex"
    "EVP_CIPHER_CTX_new"
    "EVP_EncryptInit_ex"
    "EVP_EncryptUpdate"
    "EVP_EncryptFinal_ex"
    "EVP_PKEY_CTX_new_from_name"
    "EVP_PKEY_keygen"
    "EVP_PKEY_sign"
    "EVP_PKEY_verify"
    "BIO_new"
    "BIO_new_mem_buf"
    "BIO_read_ex"
    "BIO_write_ex"
    "BIO_ctrl"
    "BIO_set_callback_ex"
    "X509_new"
    "X509_verify_cert"
    "X509_STORE_CTX_new"
    "PEM_read_bio_PrivateKey"
    "PEM_write_bio_X509"
    "d2i_X509"
    "i2d_X509"
    "d2i_AutoPrivateKey"
    "ERR_get_error"
    "ERR_error_string_n"
    "PKCS5_PBKDF2_HMAC"
    "BN_new"
    "BN_mod_exp"
    "RSA_new"
    "EC_KEY_new_by_curve_name"
    "AES_set_encrypt_key"
    "SHA256_Init"
    "HMAC_Init_ex"
    "RAND_bytes"
    "OSSL_PROVIDER_load"
    "OSSL_PROVIDER_unload"
    "OSSL_PROVIDER_get_params"
    "OSSL_PARAM_construct_utf8_string"
    "OSSL_PARAM_BLD_new"
    "OSSL_ENCODER_CTX_new_for_pkey"
    "OSSL_DECODER_CTX_new_for_pkey"
    "OSSL_STORE_open_ex"
  ];
  requiredTypes = [
    "SSL"
    "SSL_CTX"
    "SSL_SESSION"
    "SSL_METHOD"
    "SSL_verify_cb"
    "SSL_CTX_alpn_select_cb_func"
    "BIO"
    "BIO_METHOD"
    "BIO_callback_fn_ex"
    "BUF_MEM"
    "EVP_MD_CTX"
    "EVP_CIPHER_CTX"
    "EVP_PKEY"
    "EVP_PKEY_CTX"
    "BIGNUM"
    "BN_CTX"
    "RSA"
    "EC_KEY"
    "AES_KEY"
    "SHA256_CTX"
    "X509"
    "X509_STORE"
    "X509_STORE_CTX"
    "X509_STORE_CTX_verify_cb"
    "ASN1_INTEGER"
    "ASN1_STRING"
    "ASN1_ITEM"
    "pem_password_cb"
    "OSSL_LIB_CTX"
    "OSSL_PROVIDER"
    "OSSL_PARAM"
    "OSSL_PARAM_BLD"
    "OSSL_DISPATCH"
    "OSSL_ALGORITHM"
    "OSSL_FUNC_digest_init_fn"
    "OSSL_provider_init_fn"
  ];
  hosted = true;
  windowsConvention = "__cdecl";
  licenseFiles = [ "${headers}/LICENSE.txt" ];
  homepage = "https://www.openssl.org/";
  license = lib.licenses.asl20;
}

{ fetchFromGitHub, callPackage }:
let
  updateScript = callPackage ./update/default.nix { };
in
builtins.mapAttrs
  (
    _: source:
    source.overrideAttrs (old: {
      passthru = (old.passthru or { }) // {
        inherit updateScript;
      };
    })
  )
  {
    # Revisions are synchronized from releng/deps.toml and Meson wraps
    brotli = fetchFromGitHub {
      owner = "frida-forks";
      repo = "brotli";
      rev = "dd581fd4fea06096e3949ad6cb16775538d0ef47";
      # The archive's export-ignore rules omit Frida's Meson build files
      forceFetchGit = true;
      hash = "sha256-uCQCRpNrZwGHPr9Dgukb1QprreQ7sI3oR0ab21WnNsE=";
    };
    capstone = fetchFromGitHub {
      owner = "frida-forks";
      repo = "capstone";
      rev = "f919a03a5417e1c7ea3af7035225073437030ef2";
      sha256 = "sha256-nTy+1iK7Dj6k1n0hvon7CN7AAWxylbFtcQNNXnPaCUo=";
    };
    elfutils = fetchFromGitHub {
      owner = "frida-forks";
      repo = "elfutils";
      rev = "7436d958b04c34b3ee3baee240a54284ee099630";
      sha256 = "sha256-rYUhb7DvCRZvYw0KyETMc0QLu54l7Nc1qNYlRMpHpMo=";
    };
    glib = fetchFromGitHub {
      owner = "frida-forks";
      repo = "glib";
      rev = "77d626ecc2445956cf574e9f2b3e099d4e8cfad7";
      sha256 = "sha256-d6mac8+1iiPqfYrR8AN0WPb6ShQOiHIROrnQ4vcF6PE=";
    };
    glib-networking = fetchFromGitHub {
      owner = "frida-forks";
      repo = "glib-networking";
      rev = "c8d811a906659f59eabc9f4dc3ad2ba22772bf0f";
      sha256 = "sha256-aApr7tfiDP+nHUevv9h3sOYgppiNDGFviEC9rNRJTOw=";
    };
    gvdb = fetchFromGitHub {
      owner = "GNOME";
      repo = "gvdb";
      rev = "2b42fc75f09dbe1cd1057580b5782b08f2dcb400";
      sha256 = "sha256-CIdEwRbtxWCwgTb5HYHrixXi+G+qeE1APRaUeka3NWk=";
    };
    json-glib = fetchFromGitHub {
      owner = "frida-forks";
      repo = "json-glib";
      rev = "0242c39f1f60f844c9df41e83434251b06609e82";
      sha256 = "sha256-+tf3sTXM1XT5HnNZ4KHVcR+Ir8RL3uZc9rioOS3ilqc=";
    };
    libbpf = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libbpf";
      rev = "9c4e176810717e27b6990a8722b252fc1967667f";
      sha256 = "sha256-3atj/B6CkwyGe6WRP6XCPHfWtb+MFb3lxAzrKcxcYzY=";
    };
    libdwarf = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libdwarf";
      rev = "9ac8cc22cab54d72cb355a44e85db716a7006f47";
      sha256 = "sha256-SdG+k78SEVhXMczr3glmO+femb5NmpBpUi7mNtsdvvM=";
    };
    libffi = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libffi";
      rev = "5cca756802a5d27988e7f9973e1299f684cfeff7";
      sha256 = "sha256-5lUiwtRc39xozCYbw5JHTzPiXmJ4LziaNJg7/nDWsXs=";
    };
    libgee = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libgee";
      rev = "69621d2c665b75c1e064abdecd540ef1749615ee";
      sha256 = "sha256-1MiyhYtA7SxkCnq/SMfGsoh3DcdG86wYjJb7IjKSWtk=";
    };
    libiconv = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libiconv";
      rev = "2d7dbd28979f0f1ec200d0f23c0c0e403015b160";
      sha256 = "sha256-gkiYBsXVqZwq9zeR3dZq0nUla+Q7BEwz5HrKLmo0ReA=";
    };
    libnice = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libnice";
      rev = "91e2d02edb2999786d7ac854f99bdfd7832df64f";
      sha256 = "sha256-N0RGd1VwANpePzBISr/eY0WBtJOGRduYhm2lTNbzexA=";
    };
    libpsl = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libpsl";
      rev = "5d3e465d00655a23bed31a716c5db318b3a58521";
      sha256 = "sha256-C4WLlugeqlOhOZrGDxg+Fu4b7LmqG3E3OAM++ywKpnQ=";
    };
    libsoup = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libsoup";
      rev = "2537f36926436ef7ac7e2430c25755216ed54ca5";
      sha256 = "sha256-887fIaX5NNOLNnpv7noK7n88bu7gBZ7m5kCGzBqiNzU=";
    };
    libunwind = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libunwind";
      rev = "61860c614cded2a09ff48c8dee569c4179e33697";
      sha256 = "sha256-Wc1+ZHwkK1nyOREVx+6u3BEFY8i+Q31VulvK+jgHnt8=";
    };
    libusb = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libusb";
      rev = "fb3ed78f899d84638179547ca7517b31ef8cbee5";
      sha256 = "sha256-bHPb760PoIIEUdsZMeFmmMrMKosdyc2oJp9K6pDpLrE=";
    };
    libxml2 = fetchFromGitHub {
      owner = "frida-forks";
      repo = "libxml2";
      rev = "cc05411555804869bcd28613a37992021b1ca974";
      sha256 = "sha256-eAaUXUcphPw+XFo/BBvALB9AsbQkf/qMiZYEgA8glTI=";
    };
    lwip = fetchFromGitHub {
      owner = "frida-forks";
      repo = "lwip";
      rev = "a5e8a13894e6911229f59271222b26eb0aaf276f";
      sha256 = "sha256-DW6CGYkr7uXrSPxW3Z8aBSQ0c3wX+RusCEqlVMzSjgM=";
    };
    lzfse = fetchFromGitHub {
      owner = "frida-forks";
      repo = "lzfse";
      rev = "5cfb7c86919d3c2c636d0d7552b51855a611ba1c";
      sha256 = "1rk7wg8k5i4250rv91j0vx93kgs65w7x1naxkgqd7c6asv3c06x1";
    };
    minizip-ng = fetchFromGitHub {
      owner = "frida-forks";
      repo = "minizip-ng";
      rev = "6475b3c6f810f00d62bb5ed7ef90d4a985447909";
      sha256 = "sha256-8sGUPRYmAiXMLASBlHDZpAk74deVobPfxHZ+Y7ji4hc=";
    };
    nghttp2 = fetchFromGitHub {
      owner = "frida-forks";
      repo = "nghttp2";
      rev = "3e516202a0df939d6ab6bab47780fa35c5c4662b";
      sha256 = "sha256-m2tniw247iQ1xjxP/iivNvN6rE5SoLFp7kGFJCbGCMk=";
    };
    ngtcp2 = fetchFromGitHub {
      owner = "frida-forks";
      repo = "ngtcp2";
      rev = "0009518d5ac5e4ce80343fb5f3c719991ffd47af";
      sha256 = "sha256-XL3baxccgDOsbxdZEVB5Edh0bSXwxi+LpqB0Zljtq5U=";
    };
    openssl = fetchFromGitHub {
      owner = "frida-forks";
      repo = "openssl";
      rev = "a94348d1cd4fb009e7c590fe4e193c2ea89f5ab8";
      sha256 = "sha256-cp20pSp50VpfOTUd7B7C2Gtl+VskGE6iaQiGXFUpY2k=";
    };
    pcre2 = fetchFromGitHub {
      owner = "frida-forks";
      repo = "pcre2";
      rev = "683059230e4894342bb19f2776f0e50c757fde17";
      sha256 = "sha256-qqGvvCQTXnt6WNlX/60mM01akjb+fy9kc4oNQL4kDg4=";
    };
    publicsuffix = fetchFromGitHub {
      owner = "publicsuffix";
      repo = "list";
      rev = "e1b8015c3b2f0f4f8c18659c2480fc1a22c07b20";
      sha256 = "sha256-F+OmANpg7I4dBFL7PM3oJlhpDzfxrRTfo+50lQHdU2M=";
    };
    quickjs = fetchFromGitHub {
      owner = "frida-forks";
      repo = "quickjs";
      rev = "b3362371b6ebadbd97777977a01cc7bf07495750";
      sha256 = "sha256-54ZZ44My5cfFpzExA0614T80U2TJrPE0+JMbjWffAEI=";
    };
    sqlite = fetchFromGitHub {
      owner = "frida-forks";
      repo = "sqlite";
      rev = "2cfd2ffbef3fc25a11542f876a0ff8ecb2d50914";
      sha256 = "sha256-ylxNRAIO0ShlUj1aMLRBdbbiL/cOfze1lUeuMXL/irU=";
    };
    termux-elf-cleaner = fetchFromGitHub {
      owner = "frida-forks";
      repo = "termux-elf-cleaner";
      rev = "85ed0baf1ce6abc1bf2cde92c808cc853d0bf791";
      sha256 = "sha256-6lgPRHadMvQ5RTMwZI+irT6QcL5E18u8odUkrjKdbjo=";
    };
    tinycc = fetchFromGitHub {
      owner = "frida-forks";
      repo = "tinycc";
      rev = "34569171b0204e4805d597cc3d6342e49b7784a4";
      sha256 = "sha256-UlA2Fol+8UHwJsdxb0Rldu0B/IUpB91NObBqQ7OcQho=";
    };
    usrsctp = fetchFromGitHub {
      owner = "frida-forks";
      repo = "usrsctp";
      rev = "bfd359be44adc76c55efacce9a2f71ff0a7f8cd4";
      sha256 = "sha256-3CzSOKLpmct1+T1dUOtwR3X6+MEh+OlLQu3mZwLs4Ss=";
    };
    v8 = fetchFromGitHub {
      owner = "frida-forks";
      repo = "v8";
      rev = "f6d7f6610f2f21e2817ed180b72ea750a3f63ce8";
      fetchSubmodules = true;
      sha256 = "sha256-NGVpl11Hkj0/TyRzpMRXbq8DfQwWU4OQTucwICau2EU=";
    };
    vala = fetchFromGitHub {
      owner = "frida-forks";
      repo = "vala";
      rev = "cfc8f31cad85a58559f6e18061944bc87fca3f11";
      sha256 = "sha256-p5wvijQtkZ30J6rfPpPPp+PBuj9H/+wFR4LtVwr3qlE=";
    };
    xz = fetchFromGitHub {
      owner = "frida-forks";
      repo = "xz";
      rev = "68289232393af1ff1756bcf05164cedfd792df59";
      sha256 = "sha256-Rfx3pnfKIQARqQuYvlSAU5QlbiLrRmlt/+WRXf52oyY=";
    };
    zlib = fetchFromGitHub {
      owner = "frida-forks";
      repo = "zlib";
      rev = "b910f805561e24a7a25521de438c82942cd7885b";
      sha256 = "sha256-7mCl+8LXC4Z7jkdzlepSjLVIKvYrSj6WJufNjojCy40=";
    };
  }

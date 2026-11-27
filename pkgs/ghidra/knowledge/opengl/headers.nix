{
  lib,
  callPackage,
  fetchFromGitHub,
  fetchurl,
}:
let
  # Pin the registries' branch heads independently of Nixpkgs consumers
  openglRegistry = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "OpenGL-Registry";
    rev = "6af574a14089ccfee87efe230ebcdd8742859813";
    hash = "sha256-STucWu1jVFoj2Tcr7xC1fj/t71cgXypBZs0taZVrn1w=";
  };
  eglRegistry = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "EGL-Registry";
    rev = "aa39a34729e6d20b0b982e279c351976a5c91075";
    hash = "sha256-LKRUgOM8HOU77/jnWilLUK1IbYtzkVCcpWHgSy731DM=";
  };
  apacheLicense = fetchurl {
    name = "Apache-2.0.txt";
    url = "https://www.apache.org/licenses/LICENSE-2.0.txt";
    hash = "sha256-z8d0m5b2O9McPEK1xHG/dWgUBT6EfBDz6wA0F7xSPTA=";
  };
  graphicsFlags = [
    "-I${eglRegistry}/api"
    "-DGL_GLEXT_PROTOTYPES=1"
  ];
  # khrplatform.h contains the full MIT grant, the API headers their notices
  platformLicense = "${eglRegistry}/api/KHR/khrplatform.h";
in
{
  # glcorearb.h intentionally excludes removed compatibility APIs and GLX/WGL
  opengl = callPackage ../api/headers.nix {
    name = "opengl";
    headers = "${openglRegistry}/api";
    includes = [ "GL/glcorearb.h" ];
    functionPrefixes = [ "gl" ];
    typePrefixes = [ "GL" ];
    requiredFunctions = [
      "glCreateShader"
      "glSpecializeShader"
      "glSpecializeShaderARB"
      "glDebugMessageCallback"
    ];
    requiredTypes = [
      "GLenum"
      "GLintptr"
      "GLsync"
      "GLDEBUGPROC"
    ];
    # Avoid windows.h without changing the upstream Win32 stdcall convention
    # khrplatform.h defines KHRONOS_APIENTRY before any function declarations
    clangFlags = graphicsFlags ++ [ "-DAPIENTRY=KHRONOS_APIENTRY" ];
    licenseFiles = [
      "${openglRegistry}/api/GL/glcorearb.h"
      platformLicense
    ];
    homepage = "https://github.com/KhronosGroup/OpenGL-Registry";
    license = lib.licenses.mit;
  };

  # GLES 2.0 through 3.2 and GLES2 extension declarations share the gl prefix
  # Keep them in a separate archive rather than mixing desktop signatures
  gles = callPackage ../api/headers.nix {
    name = "gles";
    headers = "${openglRegistry}/api";
    includes = [
      "GLES3/gl32.h"
      "GLES2/gl2ext.h"
    ];
    functionPrefixes = [ "gl" ];
    typePrefixes = [ "GL" ];
    requiredFunctions = [
      "glCreateShader"
      "glDispatchCompute"
      "glBlendBarrier"
      "glDebugMessageCallbackKHR"
    ];
    requiredTypes = [
      "GLenum"
      "GLintptr"
      "GLsync"
      "GLDEBUGPROCKHR"
    ];
    clangFlags = graphicsFlags ++ [ "-DGL_GLES_PROTOTYPES=1" ];
    licenseFiles = [
      "${openglRegistry}/api/GLES3/gl32.h"
      "${openglRegistry}/api/GLES3/gl3platform.h"
      "${openglRegistry}/api/GLES2/gl2ext.h"
      platformLicense
    ];
    homepage = "https://github.com/KhronosGroup/OpenGL-Registry";
    license = lib.licenses.mit;
  };

  # EGL 1.5 and extensions, without choosing a native window-system ABI
  egl = callPackage ../api/headers.nix {
    name = "egl";
    headers = "${eglRegistry}/api";
    includes = [
      "EGL/egl.h"
      "EGL/eglext.h"
    ];
    functionPrefixes = [ "egl" ];
    typePrefixes = [ "EGL" ];
    requiredFunctions = [
      "eglInitialize"
      "eglGetPlatformDisplay"
      "eglCreatePlatformWindowSurface"
      "eglCreateSync"
      "eglGetPlatformDisplayEXT"
      "eglQueryDevicesEXT"
    ];
    requiredTypes = [
      "EGLDisplay"
      "EGLAttrib"
      "EGLSync"
      "EGLDeviceEXT"
      "EGLNativeFileDescriptorKHR"
    ];
    clangFlags = [
      "-DEGL_NO_PLATFORM_SPECIFIC_TYPES=1"
      "-DEGL_EGLEXT_PROTOTYPES=1"
    ];
    # Native handles differ across X11, Wayland, Win32, and macOS
    # Only retain APIs whose upstream parameters have platform-neutral types
    excludedFunctions = [
      "eglGetDisplay"
      "eglCreateWindowSurface"
      "eglCreatePixmapSurface"
      "eglCopyBuffers"
      "eglQueryNativeDisplayNV"
      "eglQueryNativeWindowNV"
      "eglQueryNativePixmapNV"
    ];
    excludedTypes = [
      "EGLNativeDisplayType"
      "EGLNativeWindowType"
      "EGLNativePixmapType"
    ];
    # EGL headers carry Apache notices, while khrplatform.h remains MIT
    licenseFiles = [
      "${eglRegistry}/api/EGL"
      platformLicense
      apacheLicense
    ];
    homepage = "https://github.com/KhronosGroup/EGL-Registry";
    license = [
      lib.licenses.asl20
      lib.licenses.mit
    ];
  };
}

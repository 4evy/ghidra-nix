# Core host APIs through OpenCL 3.1, including deprecated entry points
# Include stable Khronos/vendor extensions and SDK-free OpenGL sharing, not
# beta extensions, D3D/EGL interop, or the C++ and ICD dispatch-table headers
{
  lib,
  callPackage,
  opencl-headers,
}:
callPackage ../api/headers.nix {
  name = "opencl";
  headers = opencl-headers.src;
  includes = [
    "CL/cl.h"
    "CL/cl_ext.h"
    "CL/cl_gl.h"
  ];
  functionPrefixes = [ "cl" ];
  typePrefixes = [ "cl_" ];
  requiredFunctions = [
    "clGetPlatformIDs"
    "clGetDeviceIDs"
    "clCreateContext"
    "clCreateCommandQueue"
    "clCreateCommandQueueWithProperties"
    "clCreateBuffer"
    "clCreateImage"
    "clCreateImage2D"
    "clCreateImage3D"
    "clSetCommandQueueProperty"
    "clCreateProgramWithSource"
    "clBuildProgram"
    "clSetKernelArg"
    "clEnqueueNDRangeKernel"
    "clEnqueueTask"
    "clSetEventCallback"
    "clSVMAlloc"
    "clGetKernelSuggestedLocalWorkSize"
    "clIcdGetPlatformIDsKHR"
    "clCreateCommandQueueWithPropertiesKHR"
    "clCreateFromGLBuffer"
    "clCreateFromGLTexture"
    "clCreateFromGLTexture2D"
    "clEnqueueAcquireGLObjects"
    "clCreateEventFromGLsyncKHR"
  ];
  requiredTypes = [
    "cl_platform_id"
    "cl_device_id"
    "cl_context"
    "cl_command_queue"
    "cl_mem"
    "cl_program"
    "cl_kernel"
    "cl_event"
    "cl_image_format"
    "cl_image_desc"
    "cl_buffer_region"
    "cl_name_version"
    "cl_context_properties"
    "cl_queue_properties"
    "cl_float4"
    "cl_double16"
    "cl_GLint"
    "cl_GLuint"
    "cl_GLsync"
  ];
  clangFlags = [
    "-DCL_TARGET_OPENCL_VERSION=310"
    "-DCL_USE_DEPRECATED_OPENCL_1_0_APIS"
    "-DCL_USE_DEPRECATED_OPENCL_1_1_APIS"
    "-DCL_USE_DEPRECATED_OPENCL_1_2_APIS"
    "-DCL_USE_DEPRECATED_OPENCL_2_0_APIS"
    "-DCL_USE_DEPRECATED_OPENCL_2_1_APIS"
    "-DCL_USE_DEPRECATED_OPENCL_2_2_APIS"
  ];
  # Keep upstream SIMD union members and CL_API_CALL/CL_CALLBACK conventions
  # Freestanding Clang resource headers avoid hosted allocation dependencies
  licenseFiles = [ "${opencl-headers.src}/LICENSE" ];
  homepage = "https://github.com/KhronosGroup/OpenCL-Headers";
  license = lib.licenses.asl20;
}

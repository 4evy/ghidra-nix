# Core and platform-independent extensions, not window-system declarations
{
  lib,
  callPackage,
  vulkan-headers,
}:
callPackage ../api/headers.nix {
  name = "vulkan";
  headers = "${vulkan-headers.src}/include";
  includes = [ "vulkan/vulkan_core.h" ];
  functionPrefixes = [ "vk" ];
  typePrefixes = [ "Vk" ];
  requiredFunctions = [
    "vkCreateInstance"
    "vkCreateDevice"
    "vkQueueSubmit"
  ];
  requiredTypes = [
    "VkInstanceCreateInfo"
    "VkPhysicalDeviceProperties"
  ];
  licenseFiles = [
    "${vulkan-headers.src}/LICENSE.md"
    "${vulkan-headers.src}/LICENSES"
  ];
  homepage = "https://github.com/KhronosGroup/Vulkan-Headers";
  license = lib.licenses.mit;
}

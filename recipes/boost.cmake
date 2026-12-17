# Boost is added per library: only requested components (and their dependencies) are configured.

cmodule_recipe(boost
  VERSION 1.93.0
  PACKAGES Boost
  URL https://github.com/boostorg/boost/releases/download/boost-{version}/boost-{version}-cmake.tar.xz
  SHA256 86e28244650fe9204838a7e74fd08e3a31ba4913cafe9cd9e4da30fa192646e5
  LICENSE BSL-1.0
  DOWNLOAD_ONLY
  COMPONENT_TARGETS Boost::{component}
  OPTIONS
    # Boost.Iostreams configure-time checks link LibLZMA in try_compile(), which can't use
    # targets built as part of the build. Answer them up front: cmodule's liblzma (>= 5.2) has lzma_cputhreads.
    BOOST_IOSTREAMS_HAS_LZMA_CPUTHREADS=ON
    # Upstream default (zstd::libzstd_shared) exists only for shared zstd
    BOOST_IOSTREAMS_ZSTD_TARGET=zstd::libzstd
    # Standalone mode (default outside of Boost's superproject) doesn't link other Boost libraries:
    # Multiprecision doesn't compile without Boost.Config, and some features are disabled.
    BOOST_MATH_STANDALONE=OFF
    BOOST_MP_STANDALONE=OFF
)

# BOOST_RUNTIME_LINK=static, as in Boost's superproject (shared is the default anyway).

macro(cmodule_boost_configure)
  if(NOT CMAKE_MSVC_RUNTIME_LIBRARY AND BOOST_RUNTIME_LINK STREQUAL "static")
    set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
  endif()
endmacro()

# Boost::headers (all header directories), other targets FindBoost defines, and Boost::config.
# Some already exist if the project's own FetchContent_Declare(boost) is used: it adds Boost's superproject.

function(cmodule_boost_after)
  file(GLOB include_dirs "${source_dir}/libs/*/include" "${source_dir}/libs/numeric/*/include")

  if(TARGET Boost::headers) # superproject: don't add its libraries again
    get_property(added DIRECTORY "${source_dir}" PROPERTY SUBDIRECTORIES)
    set_property(GLOBAL PROPERTY CMODULE_BOOST_ADDED "${added}")
  else()
    add_library(boost_headers INTERFACE)
    add_library(Boost::headers ALIAS boost_headers)
  endif()
  target_include_directories(boost_headers SYSTEM INTERFACE ${include_dirs})

  if(NOT TARGET Boost::boost)
    add_library(Boost::boost ALIAS boost_headers)
    add_library(Boost::diagnostic_definitions INTERFACE IMPORTED GLOBAL)
    add_library(Boost::disable_autolinking INTERFACE IMPORTED GLOBAL)
    add_library(Boost::dynamic_linking INTERFACE IMPORTED GLOBAL)

    if(WIN32)
      target_compile_definitions(Boost::diagnostic_definitions INTERFACE BOOST_LIB_DIAGNOSTIC)
      target_compile_definitions(Boost::disable_autolinking INTERFACE BOOST_ALL_NO_LIB)
      target_compile_definitions(Boost::dynamic_linking INTERFACE BOOST_ALL_DYN_LINK)
    endif()
  endif()

  # Added before any other library: some (Stacktrace, Math, Nowide) use target Boost::config when configured.

  cmodule_boost_components(Boost config)

  # MSVC auto-linking requests b2 library names (libboost_<lib>-vc145-mt-...), never built here.
  # Some libraries (Boost.Process) don't define BOOST_<LIB>_NO_LIB: disable it for all users of Boost.Config.

  if(WIN32)
    target_compile_definitions(boost_config INTERFACE BOOST_ALL_NO_LIB)
  endif()
endfunction()

# Add libraries defining targets Boost::<name>, then libraries their targets link, recursively.
# Unknown components are skipped: generated package config reports them as not found.

function(cmodule_boost_components package)
  foreach(name IN LISTS ARGN)
    if(TARGET Boost::${name})
      continue()
    endif()

    # Directory in libs/: same name, with exceptions as in Boost's superproject (tools/cmake/include/BoostRoot.cmake).
    # Sub-targets (asio_core, log_setup, stacktrace_basic, ...): remove _<suffix> until the directory exists.

    if(name MATCHES "(unit_test_framework|prg_exec_monitor|test_exec_monitor)$")
      set(dir "test")
    elseif(name MATCHES "^(python|numpy)[0-9]*$")
      set(dir "python")
    elseif(name STREQUAL "wserialization")
      set(dir "serialization")
    else()
      string(REGEX REPLACE "^numeric_" "numeric/" dir "${name}")
      while(NOT EXISTS "${source_dir}/libs/${dir}/CMakeLists.txt" AND dir MATCHES "^(.+)_")
        set(dir "${CMAKE_MATCH_1}")
      endwhile()
    endif()

    get_property(added GLOBAL PROPERTY CMODULE_BOOST_ADDED)
    if("${source_dir}/libs/${dir}" IN_LIST added OR NOT EXISTS "${source_dir}/libs/${dir}/CMakeLists.txt")
      continue()
    endif()
    set_property(GLOBAL APPEND PROPERTY CMODULE_BOOST_ADDED "${source_dir}/libs/${dir}")

    cmodule_add_subdirectory(boost "libs/${dir}" "${dir}")

    set(libraries "")
    get_property(targets DIRECTORY "${source_dir}/libs/${dir}" PROPERTY BUILDSYSTEM_TARGETS)
    foreach(target IN LISTS targets)
      foreach(property IN ITEMS LINK_LIBRARIES INTERFACE_LINK_LIBRARIES)
        get_property(value TARGET ${target} PROPERTY ${property})
        list(APPEND libraries ${value})
      endforeach()
    endforeach()

    string(REGEX MATCHALL "Boost::[A-Za-z0-9_]+" dependencies "${libraries}")
    list(TRANSFORM dependencies REPLACE "^Boost::" "")
    list(REMOVE_DUPLICATES dependencies)
    cmodule_boost_components(${package} ${dependencies})
  endforeach()
endfunction()

# FindBoost compatibility, as in Boost's own BoostConfig.cmake

macro(cmodule_boost_config package)
  set(Boost_MAJOR_VERSION ${Boost_VERSION_MAJOR})
  set(Boost_MINOR_VERSION ${Boost_VERSION_MINOR})
  set(Boost_SUBMINOR_VERSION ${Boost_VERSION_PATCH})
  set(Boost_VERSION_STRING ${Boost_VERSION})
  set(Boost_VERSION_MACRO ${Boost_VERSION_MAJOR}0${Boost_VERSION_MINOR}0${Boost_VERSION_PATCH})

  get_target_property(Boost_INCLUDE_DIRS Boost::headers INTERFACE_INCLUDE_DIRECTORIES)
  list(FILTER Boost_INCLUDE_DIRS EXCLUDE REGEX "^\\$<") # $<BUILD_INTERFACE:...>, $<INSTALL_INTERFACE:...>
  set(Boost_LIBRARIES "")

  foreach(_cmodule_component IN LISTS ${CMAKE_FIND_PACKAGE_NAME}_FIND_COMPONENTS)
    string(TOUPPER "${_cmodule_component}" _cmodule_upper)
    if(TARGET Boost::${_cmodule_component})
      set(Boost_${_cmodule_upper}_FOUND TRUE)
      set(Boost_${_cmodule_upper}_LIBRARY Boost::${_cmodule_component})
      list(APPEND Boost_LIBRARIES Boost::${_cmodule_component})
    else()
      set(Boost_${_cmodule_upper}_FOUND FALSE)
    endif()
  endforeach()
  unset(_cmodule_upper)
endmacro()

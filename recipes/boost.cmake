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
  VARIABLES                                # FindBoost compatibility
    Boost_INCLUDE_DIRS={source_dir}
)

macro(cmodule_boost_configure)
  if(NOT CMAKE_MSVC_RUNTIME_LIBRARY)
    set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
    if(NOT BOOST_RUNTIME_LINK STREQUAL "static")
      string(APPEND CMAKE_MSVC_RUNTIME_LIBRARY "DLL")
    endif()
  endif()
endmacro()

# Boost::headers (all header directories) and compatibility targets

function(cmodule_boost_after)
  get_property(source_dir GLOBAL PROPERTY CMODULE_SOURCE_DIR_boost)

  file(GLOB path_list LIST_DIRECTORIES true "${source_dir}/libs/*" "${source_dir}/libs/numeric/*")
  set(include_list "")
  foreach(path IN LISTS path_list)
    if(IS_DIRECTORY "${path}/include")
      list(APPEND include_list "${path}/include")
    endif()
  endforeach()

  add_library(boost_headers INTERFACE)
  add_library(Boost::headers ALIAS boost_headers)
  target_include_directories(boost_headers SYSTEM INTERFACE ${include_list})

  add_library(Boost::boost INTERFACE IMPORTED GLOBAL)
  set_property(TARGET Boost::boost APPEND PROPERTY INTERFACE_LINK_LIBRARIES Boost::headers)

  add_library(Boost::diagnostic_definitions INTERFACE IMPORTED GLOBAL)
  add_library(Boost::disable_autolinking INTERFACE IMPORTED GLOBAL)
  add_library(Boost::dynamic_linking INTERFACE IMPORTED GLOBAL)

  if(WIN32)
    set_property(TARGET Boost::diagnostic_definitions PROPERTY INTERFACE_COMPILE_DEFINITIONS "BOOST_LIB_DIAGNOSTIC")
    set_property(TARGET Boost::disable_autolinking PROPERTY INTERFACE_COMPILE_DEFINITIONS "BOOST_ALL_NO_LIB")
    set_property(TARGET Boost::dynamic_linking PROPERTY INTERFACE_COMPILE_DEFINITIONS "BOOST_ALL_DYN_LINK")
  endif()
endfunction()

function(cmodule_boost_components package)
  cmodule_boost_add_libraries(${ARGN})
endfunction()

# Library directory (relative to libs/) that defines target Boost::<name>, or empty.
# Names are mapped as Boost's superproject maps them (tools/cmake/include/BoostRoot.cmake);
# other sub-targets (log_setup, stacktrace_basic, numeric_conversion, ...) by removing _<suffix>
# until the directory exists. Boost::headers and compatibility targets come from cmodule_boost_after().

function(cmodule_boost_library_path name out_var)
  get_property(source_dir GLOBAL PROPERTY CMODULE_SOURCE_DIR_boost)

  if(name MATCHES "^(boost|headers)$|linking")
    set(path "")
  elseif(name MATCHES "^(included_)?(unit_test_framework|prg_exec_monitor|test_exec_monitor)$")
    set(path "test")
  elseif(name STREQUAL "numpy")
    set(path "python")
  elseif(name STREQUAL "wserialization")
    set(path "serialization")
  else()
    string(REGEX REPLACE "^numeric_" "numeric/" path "${name}")
    while(NOT EXISTS "${source_dir}/libs/${path}/CMakeLists.txt" AND path MATCHES "_[^_/]+$")
      string(REGEX REPLACE "_[^_/]+$" "" path "${path}")
    endwhile()
  endif()

  if(path STREQUAL "" OR NOT EXISTS "${source_dir}/libs/${path}/CMakeLists.txt")
    set(path "")
  endif()
  set(${out_var} "${path}" PARENT_SCOPE)
endfunction()

# Add Boost libraries with their Boost dependencies, found as Boost's superproject finds them
# (__boost_scan_dependencies in BoostRoot.cmake): every Boost::<name> before a comment on a line
# of the library's CMakeLists.txt or after "# Boost-Include:", except those after "# Boost-Exclude:".
# Dependencies are added first. Unknown components are skipped: generated package config reports them as not found.

function(cmodule_boost_add_libraries)
  get_property(source_dir GLOBAL PROPERTY CMODULE_SOURCE_DIR_boost)

  foreach(name IN LISTS ARGN)
    cmodule_boost_library_path("${name}" path)
    if(path STREQUAL "")
      continue()
    endif()

    string(REPLACE "/" "_" lib "${path}")
    get_property(added GLOBAL PROPERTY CMODULE_BOOST_LIBRARY_${lib})
    if(added)
      continue()
    endif()
    set_property(GLOBAL PROPERTY CMODULE_BOOST_LIBRARY_${lib} TRUE)

    file(STRINGS "${source_dir}/libs/${path}/CMakeLists.txt" lines)
    set(dependencies "")
    set(excluded "")
    foreach(line IN LISTS lines)
      set(type dependencies)
      if(line MATCHES "^ *# *Boost-(Include|Exclude):? *(.*)$")
        if(CMAKE_MATCH_1 STREQUAL "Exclude")
          set(type excluded)
        endif()
        set(line "${CMAKE_MATCH_2}")
      endif()
      if(line MATCHES "^([^#]*Boost::[A-Za-z0-9_]+[^#]*)")
        string(REGEX MATCHALL "Boost::[A-Za-z0-9_]+" names "${CMAKE_MATCH_1}")
        foreach(dep IN LISTS names)
          string(REGEX REPLACE "^Boost::" "" dep "${dep}")
          cmodule_boost_library_path("${dep}" dep_path)
          if(NOT dep_path STREQUAL "" AND NOT dep_path STREQUAL path)
            list(APPEND ${type} "${dep_path}")
          endif()
        endforeach()
      endif()
    endforeach()
    if(excluded)
      list(REMOVE_ITEM dependencies ${excluded})
    endif()
    list(REMOVE_DUPLICATES dependencies)

    cmodule_boost_add_libraries(${dependencies})
    cmodule_add_subdirectory(boost "${source_dir}/libs/${path}" "${CMAKE_BINARY_DIR}/_cmodule/boost-build/${path}")

    # MSVC auto-linking requests b2 library names (libboost_<lib>-vc145-mt-...), never built here.
    # Some libraries (Boost.Process) don't define BOOST_<LIB>_NO_LIB: disable it for all users of Boost.Config.
    if(lib STREQUAL "config" AND WIN32)
      target_compile_definitions(boost_config INTERFACE BOOST_ALL_NO_LIB)
    endif()
  endforeach()
endfunction()

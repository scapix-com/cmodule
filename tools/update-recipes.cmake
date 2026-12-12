# Update recipes (VERSION and SHA256) to the latest upstream releases.
#
#   cmake -P tools/update-recipes.cmake [<recipe> [<version>]]   # default: all recipes, latest versions
#   cmake -D DRY_RUN=ON -P tools/update-recipes.cmake            # report only
#
# Latest version: the highest git tag matching the tag in recipe URL (GitHub only), e.g. v{version} -> v2.6.0.
# Pre-releases (2.6.0-rc1, 1.92.0.beta1) are ignored.
# Release assets (URL .../releases/download/<tag>/...): the highest tag whose assets exist. A release without them
# (scapix released without new scapix binaries) keeps the version of the last release with them.
# Prints "update <recipe> to version <version>" to stdout for each update; errors don't stop other recipes.

cmake_minimum_required(VERSION 3.28)

set(recipes_dir "${CMAKE_CURRENT_LIST_DIR}/../recipes")

# Versions newer than <current> from tags matching the tag in <url>, highest first.
# <out_ok>: FALSE if no versions can be found (reported).

function(newer_versions recipe url current out_var out_ok)
  set(${out_var} "" PARENT_SCOPE)
  set(${out_ok} FALSE PARENT_SCOPE)

  if(url MATCHES "^https://github\\.com/([^/]+/[^/]+)/(archive/refs/tags/(.+)\\.tar\\.|releases/download/([^/]+)/)")
    set(repo "https://github.com/${CMAKE_MATCH_1}.git")
    set(tag "${CMAKE_MATCH_3}${CMAKE_MATCH_4}")
  endif()
  if(NOT tag MATCHES "{version}")
    message("${recipe}: skipped (no GitHub tag with {version} in URL)")
    return()
  endif()

  string(REPLACE "." "\\." tag "${tag}")
  string(REPLACE "{version}" "([0-9]+(\\.[0-9]+)*)" tag "${tag}")
  string(REPLACE "{host}" ".+" tag "${tag}")

  execute_process(COMMAND git ls-remote --tags --refs "${repo}" OUTPUT_VARIABLE refs)
  string(REGEX MATCHALL "refs/tags/[^\r\n]+" refs "${refs}")

  set(found FALSE)
  set(versions "")
  foreach(ref IN LISTS refs)
    if(ref MATCHES "^refs/tags/${tag}$")
      set(found TRUE)
      if(CMAKE_MATCH_1 VERSION_GREATER current)
        list(APPEND versions "${CMAKE_MATCH_1}")
      endif()
    endif()
  endforeach()

  if(NOT found)
    message(SEND_ERROR "${recipe}: no tags matching ${tag} in ${repo}")
    return()
  endif()
  list(REMOVE_DUPLICATES versions)
  list(SORT versions COMPARE NATURAL ORDER DESCENDING)
  set(${out_var} "${versions}" PARENT_SCOPE)
  set(${out_ok} TRUE PARENT_SCOPE)
endfunction()

# Recipe call with VERSION <version> and its SHA256 (or HOST_SHA256 <host>=<hash> per host), from downloads.
# On download failure: empty <out_call>, curl status in <out_status> (22: HTTP error, like 404).

function(recipe_call_for_version call url version out_call out_status)
  set(${out_call} "" PARENT_SCOPE)
  set(${out_status} "" PARENT_SCOPE)

  string(REGEX MATCHALL "\n[ \t]*[A-Za-z0-9_]+-[A-Za-z0-9_]+=" hosts "${call}")
  list(TRANSFORM hosts REPLACE "[\n \t=]" "")
  if(NOT hosts)
    set(hosts "-")
  endif()

  set(path "${recipes_dir}/.update-recipes.download")
  foreach(host IN LISTS hosts)
    string(REPLACE "{version}" "${version}" file_url "${url}")
    string(REPLACE "{host}" "${host}" file_url "${file_url}")
    set(hash "")
    file(DOWNLOAD "${file_url}" "${path}" STATUS status)
    if(status MATCHES "^0;")
      file(SHA256 "${path}" hash)
    endif()
    file(REMOVE "${path}")
    if(NOT hash)
      set(${out_status} "${file_url}: ${status}" PARENT_SCOPE)
      return()
    endif()

    if(host STREQUAL "-")
      set(key "SHA256[ \t]+")
    else()
      set(key "${host}=")
    endif()
    string(REGEX REPLACE "(\n[ \t]*${key})[0-9a-fA-F]+" "\\1${hash}" call "${call}")
  endforeach()

  string(REGEX REPLACE "(\n[ \t]*VERSION[ \t]+)[^ \t\r\n]+" "\\1${version}" call "${call}")
  set(${out_call} "${call}" PARENT_SCOPE)
endfunction()

function(update_recipe recipe version)
  set(path "${recipes_dir}/${recipe}.cmake")
  file(READ "${path}" content)

  # Edit only cmodule_recipe() call, which ends with the first line starting with ")".
  string(FIND "${content}" "\n)" end)
  string(SUBSTRING "${content}" 0 ${end} call)
  string(SUBSTRING "${content}" ${end} -1 rest)

  string(REGEX MATCH "\n[ \t]*VERSION[ \t]+([^ \t\r\n]+)" _ "${call}")
  set(current "${CMAKE_MATCH_1}")
  string(REGEX MATCH "\n[ \t]*URL[ \t]+([^ \t\r\n]+)" _ "${call}")
  set(url "${CMAKE_MATCH_1}")

  set(explicit FALSE)
  if(version)
    set(explicit TRUE)
    set(candidates "${version}")
  else()
    newer_versions(${recipe} "${url}" "${current}" candidates ok)
    if(NOT ok)
      return()
    elseif(NOT candidates)
      message("${recipe}: ${current} is up to date")
      return()
    endif()
  endif()

  set(release_assets FALSE)
  if(url MATCHES "/releases/download/")
    set(release_assets TRUE)
  endif()

  set(new_call "")
  foreach(candidate IN LISTS candidates)
    recipe_call_for_version("${call}" "${url}" "${candidate}" new_call status)
    if(new_call)
      set(version "${candidate}")
      break()
    elseif(release_assets AND NOT explicit AND status MATCHES ": 22;")
      message("${recipe}: ${candidate} skipped (no release assets: ${status})")
    else()
      message(SEND_ERROR "${recipe}: download ${status}")
      return()
    endif()
  endforeach()

  if(NOT new_call)
    message("${recipe}: ${current} is up to date (newer releases have no assets)")
    return()
  endif()

  if(DRY_RUN)
    message("${recipe}: ${current} -> ${version} (dry run)")
  else()
    file(WRITE "${path}" "${new_call}${rest}")
    execute_process(COMMAND "${CMAKE_COMMAND}" -E echo "update ${recipe} to version ${version}")
  endif()
endfunction()

# Arguments after script name: [<recipe> [<version>]]

math(EXPR last "${CMAKE_ARGC} - 1")
foreach(i RANGE ${last})
  list(APPEND argv "${CMAKE_ARGV${i}}")
endforeach()
list(FIND argv "-P" i)
math(EXPR i "${i} + 2")
if(i LESS CMAKE_ARGC)
  list(SUBLIST argv ${i} -1 args)
  list(POP_FRONT args recipes version)
endif()

if(NOT recipes)
  file(GLOB recipes RELATIVE "${recipes_dir}" "${recipes_dir}/*.cmake")
  list(TRANSFORM recipes REPLACE "\\.cmake$" "")
endif()

foreach(recipe IN LISTS recipes)
  update_recipe(${recipe} "${version}")
endforeach()

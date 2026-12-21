# CMake 3.10 has no JSON parser. Use the checked-in C++ data for a stock
# checkout and regenerate edited catalogs in the build tree with the editor's
# own validation and layout code. Normalize Windows line endings for the hash.
set(house_root "${CMAKE_CURRENT_LIST_DIR}/..")
set(manifest "${house_root}/content/house.json")
set(snapshot "${house_root}/content/HouseCatalog.inc")
set(house_tools "${house_root}/tools/house")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
    "${manifest}" "${snapshot}" "${house_tools}/generate_header.py"
    "${house_tools}/layout.py" "${house_tools}/catalog.py")
file(READ "${manifest}" house)
string(REPLACE "\r\n" "\n" house "${house}")
string(SHA256 digest "${house}")
file(STRINGS "${snapshot}" signature LIMIT_COUNT 1)
if(signature STREQUAL "// house.json SHA256 ${digest}")
    set(HOUSE_INCLUDE_DIR "${house_root}/content")
else()
    set(HOUSE_INCLUDE_DIR "${CMAKE_CURRENT_BINARY_DIR}/generated")
    find_program(HOUSE_PYTHON NAMES python3 python NO_CMAKE_FIND_ROOT_PATH)
    if(NOT HOUSE_PYTHON)
        message(FATAL_ERROR "The house catalog changed. Install Python 3 or regenerate content/HouseCatalog.inc on the editing machine.")
    endif()
    execute_process(COMMAND "${HOUSE_PYTHON}" -B "${house_tools}/generate_header.py"
        "${HOUSE_INCLUDE_DIR}/HouseCatalog.inc" RESULT_VARIABLE result)
    if(NOT result STREQUAL "0")
        message(FATAL_ERROR "Could not generate the Pet Home catalog with ${HOUSE_PYTHON}")
    endif()
endif()

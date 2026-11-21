find_package(Qt6 REQUIRED COMPONENTS ShaderTools Core Qml Gui Quick QuickControls2 Concurrent Sql Network DBus)
find_package(PkgConfig REQUIRED)
pkg_check_modules(Qalculate IMPORTED_TARGET libqalculate REQUIRED)
pkg_check_modules(Pipewire IMPORTED_TARGET libpipewire-0.3 REQUIRED)
pkg_check_modules(Aubio IMPORTED_TARGET aubio REQUIRED)
pkg_check_modules(Udev IMPORTED_TARGET libudev REQUIRED)
pkg_check_modules(Abseil IMPORTED_TARGET absl_flat_hash_map absl_strings REQUIRED)
pkg_check_modules(Cava IMPORTED_TARGET libcava QUIET)
if(NOT Cava_FOUND)
    pkg_check_modules(Cava IMPORTED_TARGET cava REQUIRED)
endif()

set(QT_QML_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml")
qt_standard_project_setup(REQUIRES 6.9)

function(qml_module arg_TARGET)
    cmake_parse_arguments(PARSE_ARGV 1 arg "" "URI" "SOURCES;QML_FILES;LIBRARIES")

    qt_add_qml_module(${arg_TARGET}
        URI ${arg_URI}
        VERSION ${VERSION}
        SOURCES ${arg_SOURCES}
        QML_FILES ${arg_QML_FILES}
    )

    qt_query_qml_module(${arg_TARGET}
        URI module_uri
        VERSION module_version
        PLUGIN_TARGET module_plugin_target
        TARGET_PATH module_target_path
        QMLDIR module_qmldir
        TYPEINFO module_typeinfo
    )

    message(STATUS "Created QML module ${module_uri}, version ${module_version}")

    set(module_dir "${INSTALL_QMLDIR}/${module_target_path}")
    install(TARGETS ${arg_TARGET} LIBRARY DESTINATION "${module_dir}" RUNTIME DESTINATION "${module_dir}")
    install(TARGETS "${module_plugin_target}" LIBRARY DESTINATION "${module_dir}" RUNTIME DESTINATION "${module_dir}")
    install(FILES "${module_qmldir}" DESTINATION "${module_dir}")
    install(FILES "${module_typeinfo}" DESTINATION "${module_dir}")

    target_link_libraries(${arg_TARGET} PRIVATE olvex-pch Qt::Core Qt::Qml ${arg_LIBRARIES})
endfunction()

add_library(olvex-pch INTERFACE)
target_precompile_headers(olvex-pch INTERFACE
    <qobject.h>
    <qqmlintegration.h>
    <qstring.h>
    <qqmlengine.h>
    <qloggingcategory.h>
    <qvariant.h>
    <qtimer.h>
    <qdir.h>
    <qlist.h>
    <qstringlist.h>
    <qpointer.h>
)

file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/mcu_include")
file(CREATE_LINK "${CMAKE_CURRENT_SOURCE_DIR}/mcu" "${CMAKE_CURRENT_BINARY_DIR}/mcu_include/cpp" SYMBOLIC)

file(GLOB_RECURSE MCU_SOURCES mcu/*.cc)
add_library(olvex-mcu STATIC ${MCU_SOURCES})
target_include_directories(olvex-mcu PUBLIC ${CMAKE_CURRENT_SOURCE_DIR} "${CMAKE_CURRENT_BINARY_DIR}/mcu_include")
target_link_libraries(olvex-mcu PUBLIC PkgConfig::Abseil)
target_compile_options(olvex-mcu PRIVATE -w)
set_target_properties(olvex-mcu PROPERTIES POSITION_INDEPENDENT_CODE ON)

qml_module(olvex
    URI Olvex
    SOURCES
        cutils.hpp cutils.cpp
        fuzzysearcher.hpp fuzzysearcher.cpp
        colormapper.hpp colormapper.cpp
        qalculator.hpp qalculator.cpp
        appdb.hpp appdb.cpp
        requests.hpp requests.cpp
        toaster.hpp toaster.cpp
        imageanalyser.hpp imageanalyser.cpp
        keybindmanager.hpp keybindmanager.cpp
        wallpaperengine.hpp wallpaperengine.cpp
    LIBRARIES
        Qt::Gui
        Qt::Quick
        Qt::Concurrent
        Qt::Sql
        Qt::Network
        PkgConfig::Qalculate
        olvex-mcu
)

add_subdirectory(Components)
add_subdirectory(Config)
add_subdirectory(Internal)
add_subdirectory(Models)
add_subdirectory(Services)
add_subdirectory(Blobs)

cmake_minimum_required(VERSION 3.21)
project(gitweet LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 DBus Test)

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB gitweet_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM gitweet_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(gitweet_core STATIC ${gitweet_sources})
target_include_directories(gitweet_core PUBLIC src)
target_link_libraries(gitweet_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::DBus)
target_compile_options(gitweet_core PUBLIC -Wall -Wextra)

add_executable(gitweet src/main.cpp src/resources.qrc)
target_link_libraries(gitweet PRIVATE gitweet_core)

# The tests load the real Main.qml, so they carry the resources too.
enable_testing()
add_executable(gitweet_tests tests/gitweet_tests.cpp src/resources.qrc)
target_link_libraries(gitweet_tests PRIVATE gitweet_core Qt6::Test)
add_test(NAME gitweet_tests COMMAND gitweet_tests)
set_tests_properties(gitweet_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

add_executable(content_tests tests/content_tests.cpp)
target_link_libraries(content_tests PRIVATE gitweet_core Qt6::Test)
add_test(NAME content_tests COMMAND content_tests)
set_tests_properties(content_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
include(GNUInstallDirs)
install(TARGETS gitweet RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES share/gitweet.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES share/gitweet.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/gitweet)

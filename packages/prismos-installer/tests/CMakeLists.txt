# The probe check-pages.py looks through. Not part of the package.
cmake_minimum_required(VERSION 3.21)
project(prismos-installer-probe LANGUAGES CXX)
set(CMAKE_AUTOMOC ON)
set(CMAKE_CXX_STANDARD 20)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets Network Qml Quick QuickWidgets)
add_library(prismosprobe MODULE probe.cpp)
target_link_libraries(prismosprobe PRIVATE Qt6::Widgets Qt6::Network Qt6::Quick Qt6::QuickWidgets)

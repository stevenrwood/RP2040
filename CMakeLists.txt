# == DO NOT EDIT THE FOLLOWING LINES for the Raspberry Pi Pico VS Code Extension to work ==
if(WIN32)
    set(USERHOME $ENV{USERPROFILE})
else()
    set(USERHOME $ENV{HOME})
endif()
set(sdkVersion 2.1.1)
set(toolchainVersion 14_2_Rel1)
set(picotoolVersion 2.1.1)
set(picoVscode ${USERHOME}/.pico-sdk/cmake/pico-vscode.cmake)
if (EXISTS ${picoVscode})
    include(${picoVscode})
endif()
# ====================================================================================
cmake_minimum_required(VERSION 3.13)

option(ADD_HPGL "Add HPGL plugin" OFF)
 # Note: WiFi and Ethernet cannot be enabled at the same time!
option(ADD_WIFI "Add WiFi networking" OFF)
option(ADD_ETHERNET "Add Ethernet networking" ON) # CNCBuild RP23U5XBB: telnet is the production transport - USB stays unplugged except for flashing (see CNCBuild wiring/cabinet-power-and-grounding.md, 'USB is a ground path')
option(ADD_BLUETOOTH "Add Bluetooth" OFF)
# Set LWIP_DIR below to the root path of lwIP sources when the following is set ON!
option(ADD_mDNS "Add mDNS service" ON) # T41U5XBB parity (MDNS_ENABLE=1 there); needs the GRBL_BUILD shim below to compile against the srw/combined core
option(ADD_MQTT "Add MQTT client API" OFF)
#
option(AddMyPlugin "Add my_plugin.c to build" OFF)

# Select the correct board in VSCode, the following line will be updated accordingly
set(PICO_BOARD pimoroni_pga2350 CACHE STRING "Board type")

include(pico_sdk_import.cmake)

if(ADD_WIFI OR ADD_ETHERNET)
    include(networking/CMakeLists.txt)
    include(webui/CMakeLists.txt)
    if(ADD_mDNS OR ADD_MQTT)
        set(LWIP_DIR ${PICO_SDK_PATH}/lib/lwip)
        include(${LWIP_DIR}/src/Filelists.cmake)
    endif()
endif()

include(grbl/CMakeLists.txt)
include(fatfs/CMakeLists.txt)
include(motors/CMakeLists.txt)
include(trinamic/CMakeLists.txt)
include(spindle/CMakeLists.txt)
include(sdcard/CMakeLists.txt)
include(keypad/CMakeLists.txt)
include(eeprom/CMakeLists.txt)
include(fans/CMakeLists.txt)
include(bluetooth/CMakeLists.txt)
include(embroidery/CMakeLists.txt)
include(plasma/CMakeLists.txt)
include(laser/CMakeLists.txt)
include(plugins/CMakeLists.txt)
if(ADD_HPGL)
    include(hpgl/CMakeLists.txt)
endif()

project(grblHAL)
pico_sdk_init()

if(AddMyPlugin)
    add_executable(grblHAL
    main.c
    driver.c
    serial.c
    usb_serial.c
    stdio_usb_descriptors.c
    driver_spindles.c
    flash.c
    i2c.c
    spi.c
    thcad2.c
    sr16_out.c
    ioports.c
    ioports_analog.c
    timers.c
    tmc_uart.c
    my_plugin.c
    boards/pico_cnc.c
    boards/flexihal2350.c
    boards/btt_skr_pico_10.c
    boards/slblite.c
    littlefs/lfs.c
    littlefs/lfs_util.c
    littlefs_hal.c
    )
else()
    add_executable(grblHAL
    main.c
    driver.c
    serial.c
    usb_serial.c
    stdio_usb_descriptors.c
    driver_spindles.c
    flash.c
    i2c.c
    spi.c
    thcad2.c
    sr16_out.c
    ioports.c
    ioports_analog.c
    timers.c
    tmc_uart.c
    boards/pico_cnc.c
    boards/flexihal2350.c
    boards/btt_skr_pico_10.c
    boards/slblite.c
    littlefs/lfs.c
    littlefs/lfs_util.c
    littlefs_hal.c
    )
endif()

pico_generate_pio_header(grblHAL ${CMAKE_CURRENT_LIST_DIR}/driverPIO.pio)

# build_stamp.h: provenance + git-tag-derived FIRMWARE_VERSION for the srw/combined core
# (grbl.h and report.c pick it up via __has_include). Generated into the build tree at
# build time, before any grblHAL TU compiles; the script leaves the file untouched when
# the git state is unchanged so a no-op ninja run stays a no-op (see scripts/gen_build_stamp.cmake).
add_custom_target(build_stamp ALL
 COMMAND ${CMAKE_COMMAND}
  -DOUT_FILE=${CMAKE_BINARY_DIR}/build_stamp/build_stamp.h
  -DDRV_DIR=${CMAKE_CURRENT_LIST_DIR}
  -DGRBL_DIR=${CMAKE_CURRENT_LIST_DIR}/grbl
  -P ${CMAKE_CURRENT_LIST_DIR}/scripts/gen_build_stamp.cmake
 BYPRODUCTS ${CMAKE_BINARY_DIR}/build_stamp/build_stamp.h
 COMMENT "Refreshing build_stamp.h"
)
add_dependencies(grblHAL build_stamp)
target_include_directories(grblHAL PRIVATE ${CMAKE_BINARY_DIR}/build_stamp)

if(PICO_BOARD STREQUAL "pico" OR PICO_BOARD STREQUAL "pico_w")
target_compile_definitions(grblHAL PUBLIC RP_MCU=2040)
if(PICO_SDK_VERSION_STRING VERSION_GREATER_EQUAL "2.1.1")
target_compile_definitions(grblHAL PUBLIC PICO_USE_FASTEST_SUPPORTED_CLOCK=1)
endif()
else()
target_compile_definitions(grblHAL PUBLIC RP_MCU=2350)
endif()
target_compile_definitions(grblHAL PUBLIC RP2040)
target_compile_definitions(grblHAL PUBLIC NEW_FATFS)

# CNCBuild RP23U5XBB: four HBT57112C drives at 2000 pulses/rev on 1605 screws (5 mm lead,
# direct) -> 400 steps/mm. Machine config mirrors the T41U5XBB build (iMXRT1062
# grblHAL_Teensy4/src/my_machine.h, SRW block) per the operator 2026-11-28: mechanically the
# same machine except the ballscrews (steps/mm) and Z travel 300 -> 400 mm. Y is GANGED with
# auto-square (Y2 on the M3/A output with its own limit switch), so N_AXIS drops to 3 and the
# former independent-A bench arrangement is retired - shuttle-cycle.nc's A words will now
# error. Ganging itself (Y_GANGED/Y_AUTO_SQUARE) is set in my_machine.h, which the driver
# TUs that consume it do see. These are compile definitions, not my_machine.h entries,
# because the core never includes my_machine.h - a definition there would size the core's
# axis arrays differently from the driver's.
target_compile_definitions(grblHAL PUBLIC N_AXIS=3)
target_compile_definitions(grblHAL PUBLIC DEFAULT_X_STEPS_PER_MM=400.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Y_STEPS_PER_MM=400.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Z_STEPS_PER_MM=400.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_X_MAX_TRAVEL=1000.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Y_MAX_TRAVEL=1000.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Z_MAX_TRAVEL=400.0f)
# Max rate (mm/min) and acceleration (mm/sec^2), copied from the Mega V's live config per the
# operator (same HBT57112C motors). WITHOUT these the grbl floor is 500 mm/min + 10 mm/sec^2 (a
# crawl), and every NVS-fingerprint change (e.g. the N_AXIS 4->3 one) resets the axis group back
# to that floor - which is exactly what made a jog creep. Baking them in means a reset or $RST=$
# lands on a usable machine. AGGRESSIVE starting point only: 16510 mm/min on a 5 mm ballscrew is
# 3302 RPM, so expect to bring these down if the drives fault - the shuttle-cycle current reading
# is the arbiter. Ganged Y2 (M3 output) follows Y's values; no A axis at N_AXIS=3.
target_compile_definitions(grblHAL PUBLIC DEFAULT_X_MAX_RATE=16510.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Y_MAX_RATE=16510.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Z_MAX_RATE=4570.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_X_ACCELERATION=500.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Y_ACCELERATION=500.0f)
target_compile_definitions(grblHAL PUBLIC DEFAULT_Z_ACCELERATION=300.0f)
# Bench homing (operator, 2026-11-28): NO limit switches wired, so $H must never move.
# Manual homing with no cycles defined + force-set-origin makes $H declare the CURRENT
# position machine 0,0,0 (mc_homing_cycle takes the manual branch in motion_control.c when
# every cycle mask is empty), and soft limits then bound jogging to the $130-$132 travel
# from that declared zero - jog NEGATIVE from home, standard grbl machine space. Defaults
# land as $22=43, $44/$45/$46=0, $20=1, $21=0 on a settings reset. When real switches go
# in, restore the cycle masks (Z then X+Y) and drop force-set-origin/manual.
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_ENABLE=1)
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_ALLOW_MANUAL=1)
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_FORCE_SET_ORIGIN=1)
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_SINGLE_AXIS_COMMANDS=1)
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_CYCLE_0=0)
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_CYCLE_1=0)
target_compile_definitions(grblHAL PUBLIC DEFAULT_HOMING_CYCLE_2=0)
target_compile_definitions(grblHAL PUBLIC DEFAULT_SOFT_LIMIT_ENABLE=1)
# $40=1: clamp jog commands to the soft-limit envelope instead of REFUSING any jog whose
# target overshoots (grbl's default, error:15). Without it a continuous/relative jog toward a
# limit - e.g. ioSender's jog-to-extent, or G91 Z400 near the top - is rejected outright and
# the axis doesn't move at all; with it the jog runs to the boundary and stops. Verified on
# hardware 2026-11-28 (Z+ clamped to 0 instead of error:15).
target_compile_definitions(grblHAL PUBLIC DEFAULT_JOG_LIMIT_ENABLE=1)
# T41U5XBB parity, core-affecting symbols (consumed by core TUs, so they must be compile
# definitions): expressions + rotation for the macro ATC workflow, $675 default = fail M6
# when tc.macro is missing (the old packed DEFAULT_MACRO_ATC_OPTIONS=2; srw/combined core
# split it into per-flag defaults), littlefs as root-if-no-SD with YModem (=2).
target_compile_definitions(grblHAL PUBLIC NGC_EXPRESSIONS_ENABLE=1)
target_compile_definitions(grblHAL PUBLIC ROTATION_ENABLE=1)
target_compile_definitions(grblHAL PUBLIC DEFAULT_MACRO_ATC_ERROR_NO_MACRO=1)
target_compile_definitions(grblHAL PUBLIC LITTLEFS_ENABLE=2)
# Plugin-compat shims: upstream Plugin_networking (mDNS TXT records in wiznet/enet.c)
# still prints GRBL_BUILD and GRBL_VERSION, which the srw/combined core deleted. The
# records are informational only, nothing parses them: build=0 reads as "unversioned",
# version=1.1f is the frozen grbl-dialect string upstream's grbl.h carried.
target_compile_definitions(grblHAL PUBLIC GRBL_BUILD=0)
target_compile_definitions(grblHAL PUBLIC "GRBL_VERSION=\"1.1f\"")

if(ADD_WIFI)
    target_compile_definitions(grblHAL PUBLIC WIFI_ENABLE=1)
    target_compile_definitions(grblHAL PUBLIC NDEBUG)
    target_compile_definitions(grblHAL PUBLIC LWIP_CHKSUM_ALGORITHM=3)
    target_sources(grblHAL PRIVATE
     wifi.c
    )
    target_link_libraries(grblHAL PRIVATE
     pico_cyw43_arch_lwip_poll
    )
endif()

if(ADD_ETHERNET)
    target_compile_definitions(grblHAL PUBLIC ETHERNET_ENABLE=1)
    target_compile_definitions(grblHAL PUBLIC CYW43_LWIP=0)
    target_compile_definitions(grblHAL PUBLIC LWIP_NOASSERT)
    include(networking/wiznet/CMakeLists.txt)
    target_sources(grblHAL PRIVATE
     w5x00_ll_driver.c
    )
    target_link_libraries(grblHAL PRIVATE
     wiznet
     pico_lwip
     pico_lwip_nosys
    )
endif()

if(ADD_WIFI OR ADD_ETHERNET)
    target_compile_definitions(grblHAL PUBLIC WEBUI_AUTO_REPORT_INTERVAL=0)
    if(ADD_mDNS)
        target_compile_definitions(grblHAL PUBLIC LWIP_IGMP=1)
        target_compile_definitions(grblHAL PUBLIC LWIP_NUM_NETIF_CLIENT_DATA=1)
        target_compile_definitions(grblHAL PUBLIC LWIP_MDNS_RESPONDER=1)
        target_compile_definitions(grblHAL PUBLIC MDNS_MAX_SERVICES=8)
        target_compile_definitions(grblHAL PUBLIC MDNS_ENABLE=1)
        target_sources(grblHAL PRIVATE
         ${lwipmdns_SRCS}
        )
    endif()
    if(ADD_MQTT)
        target_compile_definitions(grblHAL PUBLIC MQTT_ENABLE=1)
        target_sources(grblHAL PRIVATE
         ${lwipmqtt_SRCS}
        )
        target_link_libraries(grblHAL PRIVATE
            pico_lwip_mqtt
        )
    endif()
    target_link_libraries(grblHAL PRIVATE
     networking
     webui
    )
endif()

if(ADD_BLUETOOTH)
    target_compile_definitions(grblHAL PUBLIC BLUETOOTH_ENABLE=1)
    target_compile_definitions(grblHAL PUBLIC NDEBUG)
    target_sources(grblHAL PRIVATE
     bt_native.c
    )
    target_include_directories(grblHAL PRIVATE ${PICO_SDK_PATH}/lib/btstack/src)
    target_link_libraries(grblHAL PRIVATE
     pico_btstack_classic
     pico_btstack_ble
     pico_btstack_cyw43
    )
    if(NOT ADD_WIFI)
        target_compile_definitions(grblHAL PUBLIC CYW43_LWIP=0)
        target_link_libraries(grblHAL PRIVATE
         pico_cyw43_arch_poll
        )
    endif()
endif()

if(AddMyPlugin)
    target_sources(grblHAL PRIVATE
     my_plugin.c
    )
endif()

if(ADD_HPGL)
    target_sources(grblHAL PRIVATE
     boards/citoh_cx6000.c
    )
    target_link_libraries(grblHAL PRIVATE
     hpgl
    )
endif()

target_include_directories(grblHAL PRIVATE ${CMAKE_CURRENT_LIST_DIR})
if(PICO_PLATFORM STREQUAL "rp2040" OR PICO_BOARD STREQUAL "pico" OR PICO_BOARD STREQUAL "pico_w")
target_compile_definitions(grblHAL PUBLIC RP_MCU=2040)
target_link_libraries(grblHAL PRIVATE
 hardware_rtc
)
else()
target_compile_definitions(grblHAL PUBLIC RP_MCU=2350)
endif()

target_link_libraries(grblHAL PRIVATE
 grbl
 fatfs
 sdcard
 motors
 trinamic
 spindle
 keypad
 fans
 laser
 bluetooth
 eeprom
 plasma
 misc_plugins
 embroidery
 tinyusb_device_unmarked
 pico_stdlib
 pico_unique_id
 pico_aon_timer
 cmsis_core
 hardware_adc
 hardware_dma
 hardware_uart
 hardware_pio
 hardware_i2c
 hardware_spi
 hardware_gpio
 hardware_pwm
 hardware_clocks
 hardware_flash
 hardware_watchdog
)

pico_add_extra_outputs(grblHAL)

unset(PICO_BOARD CACHE)
unset(ADD_WIFI CACHE)
unset(ADD_ETHERNET CACHE)
unset(ADD_BLUETOOTH CACHE)
unset(ADD_HPGL CACHE)
unset(ADD_mDNS CACHE)
unset(AddMyPlugin CACHE)
#target_compile_options(grblHAL PRIVATE -Og)
#add_compile_options("$<$<CONFIG:Debug>:-Og>")

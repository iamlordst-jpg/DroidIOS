# SPDX-License-Identifier: GPL-2.0-or-later
# Added to a Kernarium checkout by the DroidShell workflow.
get_target_property(_droid_kernel "${UML_ACTIVE_KERNEL_ARTIFACT_TARGET}" UML_KERNEL_IMAGE)

add_executable(DroidShell main.mm)
# The workflow assembles the .app itself, so keep CMake from making a bundle.
set_target_properties(DroidShell PROPERTIES MACOSX_BUNDLE FALSE)
target_link_libraries(DroidShell PRIVATE UML::Emulator "-framework Foundation" "-framework UIKit")
target_link_options(
    DroidShell
    PRIVATE
        # The kernel finds host functions with dlsym(), so they must be exported.
        "LINKER:-export_dynamic"
        "LINKER:-force_load,$<TARGET_FILE:uml_emulator>"
        "LINKER:-sectcreate,__TEXT,__uml_elf,${_droid_kernel}"
        "LINKER:-sectalign,__TEXT,__uml_elf,0x4000"
)
add_dependencies(DroidShell "${UML_ACTIVE_KERNEL_ARTIFACT_TARGET}")

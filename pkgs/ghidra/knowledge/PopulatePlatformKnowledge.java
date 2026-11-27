// Copies platform types into the current program and applies matching signatures
// No arguments: select by executable format. Or pass a profile or GDT paths
// Preserves user signatures and uses Ghidra's KEEP policy for type conflicts
// @category Data Types

import ghidra.app.cmd.function.ApplyFunctionDataTypesCmd;
import ghidra.app.plugin.core.datamgr.util.DataTypeArchiveUtility;
import ghidra.app.script.GhidraScript;
import ghidra.app.util.opinion.ElfLoader;
import ghidra.app.util.opinion.MachoLoader;
import ghidra.app.util.opinion.PeLoader;
import ghidra.program.model.data.*;
import ghidra.program.model.lang.LanguageID;
import ghidra.program.model.lang.Processor;
import ghidra.program.model.listing.Program;
import ghidra.program.model.symbol.SourceType;

import java.io.File;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.function.Predicate;

public class PopulatePlatformKnowledge extends GhidraScript {
    private static final LanguageID X64 = new LanguageID("x86:LE:64:default");
    private static final LanguageID X86 = new LanguageID("x86:LE:32:default");
    private static final Processor ARM64 = Processor.findOrPossiblyCreateProcessor("AARCH64");

    private record Profile(
            Predicate<Program> supports, Function<Program, String> archive, String requirement) {}

    // Compiler-derived platform declarations precede overlapping parsed headers
    // SDL versions, OpenSSL 3, and GLES require explicit ABI/profile selection
    private static final List<String> AUTOMATIC_PROFILES =
            List.of(
                    "windows", "macos", "vulkan", "opengl", "egl", "opencl", "sqlite", "curl",
                    "zlib", "zstd", "directx");

    private static final Map<String, Profile> PROFILES =
            Map.ofEntries(
                    Map.entry(
                            "windows",
                            new Profile(
                                    program ->
                                            PeLoader.PE_NAME.equals(program.getExecutableFormat())
                                                    && (X86.equals(program.getLanguageID())
                                                            || X64.equals(program.getLanguageID())),
                                    program -> "windows_" + architecture(program),
                                    "Windows declarations require an x86 or x86-64 PE program")),
                    Map.entry(
                            "xbox",
                            new Profile(
                                    program ->
                                            X86.equals(program.getLanguageID())
                                                    && program.getCompilerSpec()
                                                            .getCompilerSpecID()
                                                            .toString()
                                                            .contains("windows"),
                                    program -> "xbox_i686",
                                    "Original Xbox declarations require 32-bit x86 with a Windows"
                                            + " compiler spec")),
                    Map.entry("vulkan", portable("vulkan")),
                    Map.entry("opengl", portable("opengl")),
                    Map.entry("gles", portable("gles")),
                    Map.entry("egl", portable("egl")),
                    Map.entry("opencl", portable("opencl")),
                    Map.entry("sdl2", portable("sdl2")),
                    Map.entry("sdl3", portable("sdl3")),
                    Map.entry("sqlite", portable("sqlite")),
                    Map.entry("curl", portable("curl")),
                    Map.entry("openssl3", portable("openssl3")),
                    Map.entry("zlib", portable("zlib")),
                    Map.entry("zstd", portable("zstd")),
                    Map.entry(
                            "directx",
                            new Profile(
                                    program ->
                                            PeLoader.PE_NAME.equals(program.getExecutableFormat())
                                                    && X64.equals(program.getLanguageID()),
                                    program -> "directx_64",
                                    "DirectX declarations require an x86-64 PE program")),
                    Map.entry(
                            "macos",
                            new Profile(
                                    program ->
                                            MachoLoader.MACH_O_NAME.equals(
                                                            program.getExecutableFormat())
                                                    && (X64.equals(program.getLanguageID())
                                                            || ARM64.equals(
                                                                    program.getLanguage()
                                                                            .getProcessor()))
                                                    && program.getDefaultPointerSize() == 8
                                                    && !program.getLanguage().isBigEndian(),
                                    program ->
                                            "cgs_2016_"
                                                    + (ARM64.equals(
                                                                    program.getLanguage()
                                                                            .getProcessor())
                                                            ? "aarch64"
                                                            : "x86_64"),
                                    "macos requires a little-endian 64-bit Mach-O program")));

    @Override
    public void run() throws Exception {
        if (currentProgram == null) {
            throw new IllegalArgumentException("Open or import a program first");
        }
        String[] args = getScriptArgs();
        String profile = args.length == 0 ? "auto" : args[0];
        List<File> files = new ArrayList<>();
        Profile selected = PROFILES.get(profile);
        if (profile.equals("auto")) {
            // Replace obsolete stock Windows and 32-bit macOS declarations
            if (!PROFILES.get("macos").supports().test(currentProgram)
                    && !PROFILES.get("windows").supports().test(currentProgram)) {
                for (String name : DataTypeArchiveUtility.getArchiveList(currentProgram)) {
                    files.add(bundled(name));
                }
            }
            for (String name : AUTOMATIC_PROFILES) {
                Profile candidate = PROFILES.get(name);
                if (candidate.supports().test(currentProgram)) {
                    files.add(bundled(candidate.archive().apply(currentProgram)));
                }
            }
        } else if (selected != null) {
            if (!selected.supports().test(currentProgram)) {
                throw new IllegalArgumentException(selected.requirement());
            }
            files.add(bundled(selected.archive().apply(currentProgram)));
        } else {
            for (String path : args) {
                File file = new File(path);
                if (!file.isFile() || !path.endsWith(".gdt")) {
                    throw new IllegalArgumentException(
                            "Expected auto, windows, xbox, vulkan, opengl, gles, egl, opencl,"
                                    + " sdl2, sdl3, sqlite, curl, openssl3, zlib, zstd, directx,"
                                    + " macos, or existing .gdt paths: "
                                    + path);
                }
                files.add(file);
            }
        }
        List<DataTypeManager> archives = new ArrayList<>();
        try {
            for (File file : files) {
                FileDataTypeManager archive = FileDataTypeManager.openFileArchive(file, false);
                archives.add(archive);
                if (archive.getDataOrganization().getPointerSize()
                        != currentProgram.getDefaultPointerSize()) {
                    throw new IllegalArgumentException(
                            "Archive pointer size does not match program: " + file);
                }
            }
            try (var transaction = currentProgram.openTransaction("Populate platform knowledge")) {
                transaction.abortOnClose();
                DataTypeManager target = currentProgram.getDataTypeManager();
                for (DataTypeManager archive : archives) {
                    // Bulk resolution shares Ghidra's equivalence cache across
                    // the archive
                    List<DataType> types = new ArrayList<>();
                    archive.getAllDataTypes(types);
                    target.addDataTypes(types, DataTypeConflictHandler.KEEP_HANDLER, monitor);
                    println("Populated " + archive.getName() + " into " + currentProgram.getName());
                    // Apply archives separately to avoid ambiguous definitions
                    // Earlier imports win, preserving user-defined signatures
                    var apply =
                            new ApplyFunctionDataTypesCmd(
                                    List.of(archive), null, SourceType.IMPORTED, false, false);
                    if (!apply.applyTo(currentProgram, monitor)) {
                        throw new IllegalStateException(apply.getStatusMsg());
                    }
                }
                monitor.checkCancelled();
                transaction.commit();
            }
        } finally {
            for (DataTypeManager archive : archives) {
                archive.close();
            }
        }
    }

    private static Profile portable(String name) {
        return new Profile(
                program -> apiPlatform(program) != null,
                program -> name + "_" + apiPlatform(program) + "_" + architecture(program),
                name
                        + " requires x86/x86-64 Windows or little-endian x86-64/AArch64 ELF or"
                        + " Mach-O");
    }

    private static String architecture(Program program) {
        if (ARM64.equals(program.getLanguage().getProcessor())) {
            return "aarch64";
        }
        return X64.equals(program.getLanguageID()) ? "x86_64" : "x86";
    }

    private static String apiPlatform(Program program) {
        if (PeLoader.PE_NAME.equals(program.getExecutableFormat())
                && (X86.equals(program.getLanguageID()) || X64.equals(program.getLanguageID()))) {
            return "windows";
        }
        if (program.getDefaultPointerSize() != 8
                || program.getLanguage().isBigEndian()
                || !(X64.equals(program.getLanguageID())
                        || ARM64.equals(program.getLanguage().getProcessor()))) {
            return null;
        }
        if (ElfLoader.ELF_NAME.equals(program.getExecutableFormat())) {
            return "linux";
        }
        return MachoLoader.MACH_O_NAME.equals(program.getExecutableFormat()) ? "macos" : null;
    }

    private File bundled(String name) throws Exception {
        var resource = DataTypeArchiveUtility.findArchiveFile(name);
        if (resource == null) {
            throw new IllegalStateException("Missing bundled platform archive: " + name);
        }
        return resource.getFile(false);
    }
}

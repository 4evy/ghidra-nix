// Exports compiler-derived API signatures and named types from DWARF carriers
// @category Data Types

import com.google.gson.JsonParser;

import ghidra.app.script.GhidraScript;
import ghidra.program.model.data.*;
import ghidra.util.PlatformArchiveBuild;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;

public class BuildFrameworkArchive extends GhidraScript {
    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        Path output = Path.of(args[1]);
        CategoryPath category = new CategoryPath(args.length > 2 ? args[2] : "/CGSInternal");
        try (var metadata = PlatformArchiveBuild.open("export");
                var reader = Files.newBufferedReader(Path.of(args[0]));
                var archive =
                        FileDataTypeManager.createFileArchive(
                                output.toFile(),
                                currentProgram.getLanguageID(),
                                currentProgram.getCompilerSpec().getCompilerSpecID())) {
            var names = JsonParser.parseReader(reader).getAsJsonArray();
            var declarations = new ArrayList<DataType>(names.size());
            try (var transaction = archive.openTransaction("Export framework declarations")) {
                transaction.abortOnClose();
                for (var entry : names) {
                    monitor.checkCancelled();
                    String name = entry.getAsString();
                    var symbols =
                            currentProgram.getSymbolTable().getGlobalSymbols("ghidra_type_" + name);
                    if (symbols.isEmpty()) {
                        throw new IllegalStateException("Missing compiler type carrier: " + name);
                    }
                    var data = getDataAt(symbols.get(0).getAddress());
                    if (data == null
                            || !(data.getDataType() instanceof Pointer pointer)
                            || !(pointer.getDataType() instanceof FunctionDefinition prototype)) {
                        throw new IllegalStateException("Missing DWARF function type: " + name);
                    }
                    // Copy convention, flags, and comments along with the types
                    var function = new FunctionDefinitionDataType(category, name, prototype);
                    declarations.add(function);
                }
                if (args.length > 3) {
                    try (var typesReader = Files.newBufferedReader(Path.of(args[3]))) {
                        for (var entry : JsonParser.parseReader(typesReader).getAsJsonArray()) {
                            monitor.checkCancelled();
                            String name = entry.getAsString();
                            var symbols =
                                    currentProgram
                                            .getSymbolTable()
                                            .getGlobalSymbols("ghidra_typeinfo_" + name);
                            if (symbols.isEmpty()) {
                                throw new IllegalStateException(
                                        "Missing named type carrier: " + name);
                            }
                            var data = getDataAt(symbols.get(0).getAddress());
                            if (data == null
                                    || !(data.getDataType() instanceof Pointer pointer)
                                    || pointer.getDataType() == null) {
                                throw new IllegalStateException(
                                        "Missing DWARF named type: " + name);
                            }
                            declarations.add(pointer.getDataType());
                        }
                    }
                }
                // Share the equivalence cache across the whole header inventory
                archive.addDataTypes(
                        declarations, DataTypeConflictHandler.DEFAULT_HANDLER, monitor);
                transaction.commit();
            }
            archive.save();
            println(
                    "Exported "
                            + names.size()
                            + " compiler-derived signatures for "
                            + currentProgram.getLanguageID());
        }
        Files.createFile(Path.of(output + ".complete"));
    }
}
